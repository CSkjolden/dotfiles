package main

import (
	"bytes"
	"context"
	"errors"
	"io"
	"log"
	"net"
	"net/http"
	"net/http/httputil"
	"net/url"
	"os"
	"os/signal"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"
)

// fifoSemaphore is a strict-FIFO, context-cancellable semaphore so queued
// coding agents are served in arrival order without starvation or slot leaks.
type fifoSemaphore struct {
	mu      sync.Mutex
	limit   int
	inUse   int
	waiters []chan struct{}
}

func newFIFOSemaphore(limit int) *fifoSemaphore {
	if limit < 1 {
		limit = 1
	}
	return &fifoSemaphore{limit: limit}
}

func (s *fifoSemaphore) Acquire(ctx context.Context) error {
	s.mu.Lock()
	if s.inUse < s.limit && len(s.waiters) == 0 {
		s.inUse++
		s.mu.Unlock()
		return nil
	}
	ch := make(chan struct{}, 1)
	s.waiters = append(s.waiters, ch)
	s.mu.Unlock()

	select {
	case <-ch:
		return nil
	case <-ctx.Done():
		s.mu.Lock()
		removed := false
		for i, w := range s.waiters {
			if w == ch {
				s.waiters = append(s.waiters[:i], s.waiters[i+1:]...)
				removed = true
				break
			}
		}
		s.mu.Unlock()
		if !removed {
			// Release() already popped ch from waiters and is guaranteed to send on it;
			// wait for that handoff and immediately pass the slot on so it never leaks.
			<-ch
			s.Release()
		}
		return ctx.Err()
	}
}

func (s *fifoSemaphore) Release() {
	s.mu.Lock()
	if len(s.waiters) > 0 {
		next := s.waiters[0]
		s.waiters[0] = nil
		s.waiters = s.waiters[1:]
		s.mu.Unlock()
		next <- struct{}{}
		return
	}
	s.inUse--
	s.mu.Unlock()
}

type byteBufferPool struct {
	pool sync.Pool
}

func newByteBufferPool(size int) *byteBufferPool {
	return &byteBufferPool{
		pool: sync.Pool{
			New: func() any {
				b := make([]byte, size)
				return &b
			},
		},
	}
}

func (p *byteBufferPool) Get() []byte {
	return *p.pool.Get().(*[]byte)
}

func (p *byteBufferPool) Put(b []byte) {
	p.pool.Put(&b)
}

type noRetryKey struct{}

func isGenerationPath(path string) bool {
	switch strings.TrimSuffix(path, "/") {
	case "/v1/chat/completions", "/v1/completions", "/v1/responses", "/v1/messages":
		return true
	default:
		return false
	}
}

func isVoicePriority(r *http.Request) bool {
	p := strings.ToLower(strings.TrimSpace(r.Header.Get("X-Priority")))
	return p == "voice" || p == "high"
}

func envOr(key, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		return v
	}
	return fallback
}

func envIntOr(key string, fallback int) int {
	if v := strings.TrimSpace(os.Getenv(key)); v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			return n
		}
	}
	return fallback
}

func main() {
	listenAddr := envOr("OMLX_PROXY_LISTEN", "0.0.0.0:8000")
	backendRaw := envOr("OMLX_PROXY_BACKEND", "http://127.0.0.1:8005")
	codingLimit := envIntOr("OMLX_PROXY_CODING_CONCURRENCY", 1)

	backendURL, err := url.Parse(backendRaw)
	if err != nil {
		log.Fatalf("invalid OMLX_PROXY_BACKEND %q: %v", backendRaw, err)
	}

	dialer := &net.Dialer{
		Timeout:   5 * time.Second,
		KeepAlive: 30 * time.Second,
	}

	// Retry ECONNREFUSED briefly on inference traffic so requests aren't dropped
	// during an oMLX restart, while keeping /health probes immediate.
	transport := &http.Transport{
		DialContext: func(ctx context.Context, network, addr string) (net.Conn, error) {
			noRetry, _ := ctx.Value(noRetryKey{}).(bool)
			deadline := time.Now().Add(10 * time.Second)
			for {
				conn, err := dialer.DialContext(ctx, network, addr)
				if err == nil || noRetry || !errors.Is(err, syscall.ECONNREFUSED) {
					return conn, err
				}
				if time.Now().After(deadline) {
					return nil, err
				}
				select {
				case <-ctx.Done():
					return nil, ctx.Err()
				case <-time.After(200 * time.Millisecond):
				}
			}
		},
		MaxIdleConns:          64,
		MaxIdleConnsPerHost:   64,
		IdleConnTimeout:       90 * time.Second,
		DisableCompression:    true,
		WriteBufferSize:       64 * 1024,
		ReadBufferSize:        64 * 1024,
		ResponseHeaderTimeout: 0, // Allow arbitrarily long prefills without dropping
		ForceAttemptHTTP2:     false,
	}

	proxy := &httputil.ReverseProxy{
		Rewrite: func(pr *httputil.ProxyRequest) {
			pr.SetURL(backendURL)
			pr.Out.Host = pr.In.Host
		},
		Transport:     transport,
		FlushInterval: -1, // Immediate SSE chunk flushing
		BufferPool:    newByteBufferPool(32 * 1024),
		ErrorHandler: func(w http.ResponseWriter, r *http.Request, err error) {
			if errors.Is(err, context.Canceled) {
				return
			}
			log.Printf("[omlx-proxy] upstream error (%s %s): %v", r.Method, r.URL.Path, err)
			http.Error(w, "oMLX backend unavailable", http.StatusBadGateway)
		},
	}

	codingSem := newFIFOSemaphore(codingLimit)

	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/health" {
			r = r.WithContext(context.WithValue(r.Context(), noRetryKey{}, true))
			proxy.ServeHTTP(w, r)
			return
		}

		if r.Method == http.MethodPost && isGenerationPath(r.URL.Path) && !isVoicePriority(r) {
			// Read the request body before waiting on the semaphore so Go's net/http
			// starts background disconnect detection (r.Context() cancels immediately
			// if a queued client aborts) and slow uploads never hold the inference slot.
			if r.Body != nil {
				body, err := io.ReadAll(r.Body)
				_ = r.Body.Close()
				if err != nil {
					if errors.Is(err, context.Canceled) {
						return
					}
					http.Error(w, "failed to read request body", http.StatusBadRequest)
					return
				}
				r.Body = io.NopCloser(bytes.NewReader(body))
				r.ContentLength = int64(len(body))
				r.GetBody = func() (io.ReadCloser, error) {
					return io.NopCloser(bytes.NewReader(body)), nil
				}
			}
			if err := codingSem.Acquire(r.Context()); err != nil {
				return
			}
			defer codingSem.Release()
		}

		proxy.ServeHTTP(w, r)
	})

	server := &http.Server{
		Addr:              listenAddr,
		Handler:           handler,
		ReadHeaderTimeout: 30 * time.Second,
		ReadTimeout:       0, // Large prompts & queued bodies must never time out
		WriteTimeout:      0, // Long SSE streams must never be cut off
		IdleTimeout:       120 * time.Second,
	}

	errCh := make(chan error, 1)
	go func() {
		log.Printf("[omlx-proxy] listening on %s -> %s (coding_concurrency=%d, voice=bypass)", listenAddr, backendRaw, codingLimit)
		if err := server.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			errCh <- err
		}
		close(errCh)
	}()

	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)

	select {
	case err := <-errCh:
		if err != nil {
			log.Fatalf("[omlx-proxy] fatal: %v", err)
		}
	case sig := <-sigCh:
		log.Printf("[omlx-proxy] received %s; draining in-flight requests...", sig)
		ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
		defer cancel()
		_ = server.Shutdown(ctx)
	}
}
