{ ... }:
{
  imports = [
    ../darwin/mac-studio.nix

    ../profiles/core.nix
    ../profiles/server.nix
    ../features/ai-server
  ];

  # Headless Mac Studio hardware radios: toggle to true if wireless networking/peripherals are needed
  hardware.macStudio = {
    wifi.enable = false;
    bluetooth.enable = false;
  };

  services.aiServer = {
    enable = true;
    storageDir = "/Volumes/StudioStorage";

    omlx = {
      enable = true;
      port = 8000; # Metal GPU: Inkling 2 Mini + Qwen 3.6 35B-A3B + d3-nano
      maxConcurrentRequests = 2;
      voicePriorityProxy.enable = true; # Proxy on :8000 -> oMLX on :8005 (2 coding slots + 1 reserved voice slot)
      maxContextWindow = 262144; # 256 Ki tokens (128 x 2048-token paged cache blocks)
      thinkingBudgetTokens = 2048; # Default fallback cap (>99th percentile of normal coding turns)
      maxToolResultTokens = 8192; # Truncate individual runaway tool outputs at line boundary with <truncated/> tag
      defaultModel = "mike2307/Inkling-2-Mini-Prime-oQ4e-mtp";
      models = [
        "Jundot/d3-nano-oQ8e"
        "mike2307/Inkling-2-Mini-Prime-oQ4e-mtp"
        "mlx-community/Inkling-2-Mini-oQ4e-mtp"
        "Aule14/Inkling-2-Mini-Unbound-v3-oQ4e-mtp"
        "mlx-community/Qwen4-35B-A3B-oQ4e-mtp"
      ];
      # Leave all models unpinned: LRU eviction auto-swaps on demand while
      # idle_timeout_seconds = null keeps the active LLM resident. Unpinning d3-nano frees 2.6 GB wired RAM.
      pinnedModels = [ ];
      modelSettings = {
        "mike2307/Inkling-2-Mini-Prime-oQ4e-mtp" = {
          mtp_enabled = true;
          mtp_adaptive_max_depth = 4;
          turboquant_kv_enabled = false;
          thinking_budget_enabled = true;
          thinking_budget_tokens = 4096;
          loopcd_enabled = false;
          loopcd_skip_thinking = true;
        };
        "mlx-community/Inkling-2-Mini-oQ4e-mtp" = {
          mtp_enabled = true;
          mtp_adaptive_max_depth = 4; # Depths 1-3 capture 99.2% of accepted tokens; cap at 4 to eliminate dead draft passes
          turboquant_kv_enabled = false; # Inkling 2 requires dense BF16 KV attention
          thinking_budget_enabled = true;
          thinking_budget_tokens = 4096; # Safety cap; primary reasoning control is reasoning_effort
          loopcd_enabled = false; # Set true (+ loopcd_skip_thinking = true) to trade speed for accuracy
          loopcd_skip_thinking = true;
        };
        "Aule14/Inkling-2-Mini-Unbound-v3-oQ4e-mtp" = {
          mtp_enabled = true;
          mtp_adaptive_max_depth = 4;
          turboquant_kv_enabled = false;
          thinking_budget_enabled = true;
          thinking_budget_tokens = 4096;
          loopcd_enabled = false;
          loopcd_skip_thinking = true;
        };
        "mlx-community/Qwen4-35B-A3B-oQ4e-mtp" = {
          mtp_enabled = true;
          mtp_adaptive_max_depth = 4;
          qwen4_ple_ssd_offload = true; # Offload 12.8 GB N-gram/PLE table to SSD mmap; drops resident RAM from 35.2 GB to 22.4 GB
          trust_remote_code = true; # Required for Qwen4 tokenizer & AutoProcessor
          turboquant_kv_enabled = true;
          turboquant_kv_scheme = "affine8";
          turboquant_kv_bits = 8.0; # 8-bit Affine8 KV cache (~2.14 GB at 195k tokens; supports 2 parallel streams with zero Rust syntax degradation)
          turboquant_skip_last = true;
          thinking_budget_enabled = true;
          thinking_budget_tokens = 2048; # >99th percentile of normal coding turns (p50=140, p95=1046, p99=1892)
          temperature = 1.0;
          top_p = 0.95;
          top_k = 20;
        };
      };
      memoryGuardGb = 34.0;
      hotCacheGb = 0; # Rely on NVMe SSD (~6ms restore) + OS page cache; reclaims 2 GB wired RAM for deep prefill headroom
      initialCacheBlocks = 128; # Pre-allocate 128 blocks (~262k tokens) upfront to prevent Metal heap fragmentation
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
