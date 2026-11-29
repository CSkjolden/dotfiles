{ ... }:
{
  imports = [
    ../darwin/mac-studio.nix

    ../profiles/core.nix
    ../profiles/server.nix
    ../features/ai-server
  ];

  services.aiServer = {
    enable = true;
    storageDir = "/Volumes/StudioStorage";

    omlx = {
      enable = true;
      port = 8000; # Metal GPU: Inkling 2 Mini + Qwen 3.6 35B-A3B + d3-nano
      maxConcurrentRequests = 1;
      voicePriorityProxy.enable = true; # Proxy on :8000 -> oMLX on :8005 (1 coding slot + 1 reserved voice slot)
      maxContextWindow = 153600; # 150 Ki tokens (75 x 2048-token paged cache blocks)
      thinkingBudgetTokens = 2048; # Default fallback cap (>99th percentile of normal coding turns)
      maxToolResultTokens = 8192; # Truncate individual runaway tool outputs at line boundary with <truncated/> tag
      defaultModel = "mlx-community/Inkling-2-Mini-oQ4e-mtp";
      models = [
        "Jundot/d3-nano-oQ8e"
        "mlx-community/Inkling-2-Mini-oQ4e-mtp"
        "Jundot/Qwen3.6-35B-A3B-oQ4e-mtp"
      ];
      # Pin only the tiny 2.5 GiB SystemOne intent router; leave large LLMs unpinned so
      # idle_timeout_seconds = null keeps the active LLM resident while LRU eviction auto-swaps on demand.
      pinnedModels = [
        "Jundot/d3-nano-oQ8e"
      ];
      modelSettings = {
        "mlx-community/Inkling-2-Mini-oQ4e-mtp" = {
          mtp_enabled = true;
          mtp_adaptive_max_depth = null; # Let DSpark use its full block_size=8 (up to 7 draft tokens)
          turboquant_kv_enabled = false; # Inkling 2 requires dense BF16 KV attention
          thinking_budget_enabled = true;
          thinking_budget_tokens = 4096; # Safety cap; primary reasoning control is reasoning_effort
          loopcd_enabled = false; # Set true (+ loopcd_skip_thinking = true) to trade speed for accuracy
          loopcd_skip_thinking = true;
        };
        "Jundot/Qwen3.6-35B-A3B-oQ4e-mtp" = {
          mtp_enabled = true;
          mtp_adaptive_max_depth = 5;
          turboquant_kv_enabled = true;
          turboquant_kv_scheme = "affine8";
          turboquant_kv_bits = 8.0;
          turboquant_skip_last = true;
          thinking_budget_enabled = true;
          thinking_budget_tokens = 2048; # >99th percentile of normal coding turns (p50=140, p95=1046, p99=1892)
        };
      };
      memoryGuardGb = 34.0;
      hotCacheGb = 2;
    };

    stt = {
      enable = true;
      port = 8001; # Apple Neural Engine (CoreML): Whisper Large v3 Turbo (632MB palettized ANE)
      modelVariant = "openai_whisper-large-v3-v20240930_turbo_632MB";
    };

    tts = {
      enable = true;
      port = 8002; # CPU + AMX Coprocessor: Kokoro-82M ONNX (CPUExecutionProvider)
      model = "onnx-community/Kokoro-82M-v1.0-ONNX";
      defaultVoice = "bf_emma";
      defaultSpeed = 1.2;
    };
  };
}
