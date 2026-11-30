{ ... }:
let
  # Pi package sources, e.g. "npm:@scope/pi-tools@1.0.0" or "git:github.com/user/repo@v1".
  # Pin versions: unpinned sources are re-checked on every start.
  piPackages = [
    "npm:@juicesharp/rpiv-ask-user-question@2.15.0"
    "npm:@juicesharp/rpiv-todo@2.15.0"
    "npm:pi-subagents@0.88.0"
  ];
in
{
  homebrew.brews = [
    "pi-coding-agent" # Minimal terminal coding agent (pi.dev)
  ];

  # Only models.json is managed: pi rewrites settings.json and auth.json itself
  # (/model, /login), so those must stay writable and out of the nix store.
  home-manager.sharedModules = [
    ({ pkgs, lib, config, ... }: {
      # Merge declared packages into the writable settings.json; pi installs
      # them itself on next start or /reload.
      home.activation.piPackages = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        settings="${config.home.homeDirectory}/.pi/agent/settings.json"
        mkdir -p "$(dirname "$settings")"
        [ -f "$settings" ] || echo '{}' > "$settings"
        ${pkgs.jq}/bin/jq --argjson pkgs '${builtins.toJSON piPackages}' \
          '.packages = ((.packages // []) - ["npm:@sting8k/pi-vcc@0.11.2"] + $pkgs | unique)
           | .defaultProvider = (.defaultProvider // "omlx")
           | .defaultModel = "Inkling-2-Mini-Prime-oQ4e-mtp"
           | .defaultThinkingLevel = "low"
           | del(.defaultTools)
           | .thinkingBudgets = ((.thinkingBudgets // {}) * { minimal: 512, low: 1024, medium: 2048, high: 4096 })
           | .keepRecentTokens = 50000
           | .reserveTokens = 20000' \
          "$settings" > "$settings.tmp" \
          && mv "$settings.tmp" "$settings"
      '';

      # Global user-level instructions (~160 tokens) loaded into every Pi session.
      home.file.".pi/agent/AGENTS.md".text = ''
        - BIAS FOR ACTION: Make at most 3 exploratory read/search calls before you must make a concrete file edit or test run. Formulate a hypothesis and edit code; never explore in circles.
        - ONE DELIVERABLE AT A TIME: When given a multi-step task, pick ONE concrete deliverable, implement it, verify with tests, and move on. Never try to solve all deliverables in your head before writing code.
        - MINIMAL THINKING ON PROBING: When executing routine search, read, or status commands, keep thinking under 50 words. Save deep reasoning only for designing complex logic or debugging test failures.
        - TRUST DISK OVER MEMORY: Your source of truth is the current workspace on disk (`git status` and `git diff`), not old conversation turns. Never spend turns trying to recall old history.
        - Search with `rg -n` before reading large files; use `read` with `offset` and `limit` instead of reading whole files over 200 lines.
        - Use unescaped `|` for alternation in `rg` (`rg -n "foo|bar"`), never `\|`.
        - For `edit`, always pass `path` as a top-level parameter (`{"path": "...", "edits": [{"oldText": "...", "newText": "..."}]}`), never inside `edits[]`.
        - Pass quiet flags (`-q` / `--quiet`) to test and build runners, and pipe large command outputs (`git diff`, `git log`) through `rg`, `head`, or `tail`.
        - Never stage, diff, or list generated build or dependency directories.
      '';

      home.file.".pi/agent/models.json".source = (pkgs.formats.json { }).generate "pi-models.json" {
        "$schema" = "https://pi.dev/schemas/models.schema.json";
        providers.omlx = {
          name = "oMLX (Mac Studio)";
          baseUrl = "http://AI-Studio:8000/v1";
          api = "openai-completions";
          apiKey = "omlx"; # dummy key; local server ignores it
          models = [
            {
              id = "Inkling-2-Mini-Prime-oQ4e-mtp";
              name = "Inkling 2 Mini Prime v1.1 (Mac Studio)";
              reasoning = true;
              input = [ "text" "image" ];
              contextWindow = 180224; # 180 Ki tokens (88 x 2048-token blocks; aligns with oMLX's 96 pre-allocated initial cache blocks)
              maxTokens = 32768;
              thinkingLevelMap = {
                off = "none";
                minimal = "minimal";
                low = "low";
                medium = "medium";
                high = "high";
                xhigh = "xhigh";
                max = "max";
              };
              compat = {
                thinkingFormat = "openai";
                supportsReasoningEffort = true;
                thinkingTokenBudgetField = "thinking_budget";
              };
            }
            {
              id = "Inkling-2-Mini-Unbound-v3-oQ4e-mtp";
              name = "Inkling 2 Mini Unbound v3 (Mac Studio)";
              reasoning = true;
              input = [ "text" "image" ];
              contextWindow = 180224; # 180 Ki tokens (88 x 2048-token blocks; aligns with oMLX's 96 pre-allocated initial cache blocks)
              maxTokens = 32768;
              thinkingLevelMap = {
                off = "none";
                minimal = "minimal";
                low = "low";
                medium = "medium";
                high = "high";
                xhigh = "xhigh";
                max = "max";
              };
              compat = {
                thinkingFormat = "openai";
                supportsReasoningEffort = true;
                thinkingTokenBudgetField = "thinking_budget";
              };
            }
            {
              id = "Inkling-2-Mini-oQ4e-mtp";
              name = "Inkling 2 Mini (Mac Studio)";
              reasoning = true;
              input = [ "text" "image" ];
              contextWindow = 180224; # 180 Ki tokens (88 x 2048-token blocks; aligns with oMLX's 96 pre-allocated initial cache blocks)
              maxTokens = 32768;
              thinkingLevelMap = {
                off = "none";
                minimal = "minimal";
                low = "low";
                medium = "medium";
                high = "high";
                xhigh = "xhigh";
                max = "max";
              };
              compat = {
                thinkingFormat = "openai";
                supportsReasoningEffort = true;
                thinkingTokenBudgetField = "thinking_budget";
              };
            }
            {
              id = "Qwen3.6-35B-A3B-oQ4e-mtp";
              name = "Qwen 3.6 35B-A3B (Mac Studio)";
              reasoning = true;
              input = [ "text" "image" ];
              contextWindow = 122880; # 120 Ki tokens (60 x 2048-token blocks; leaves ~95k working room above Paseo's ~25k base prompt while compacting well below oMLX's 150k cap)
              maxTokens = 32768;
              compat = {
                thinkingFormat = "chat-template";
                chatTemplateKwargs = {
                  enable_thinking = { "$var" = "thinking.enabled"; };
                };
                thinkingTokenBudgetField = "thinking_budget";
              };
            }
          ];
        };
      };
    })
  ];
}
