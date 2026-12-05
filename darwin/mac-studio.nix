{ config, lib, pkgs, ... }:
let
  user = config.system.primaryUser;
  radioCfg = config.hardware.macStudio;

  # Consumer / GUI / telemetry User LaunchAgents that load even in Background (SSH) sessions
  disabledUserAgents = [
    # Apple Intelligence & Proactive / CoreDuet / Biome
    "com.apple.intelligenceplatformd"
    "com.apple.intelligenceflowd"
    "com.apple.intelligencecontextd"
    "com.apple.intelligencetasksd"
    "com.apple.privatecloudcomputed"
    "com.apple.callintelligenced"
    "com.apple.duetexpertd"
    "com.apple.knowledge-agent"
    "com.apple.knowledgeconstructiond"
    "com.apple.BiomeAgent"
    "com.apple.suggestd"
    "com.apple.triald"
    "com.apple.parsec-fbf"

    # Siri, Voice & Dictation
    "com.apple.Siri.agent"
    "com.apple.SiriTTSTrainingAgent"
    "com.apple.sirittsd"
    "com.apple.siriactionsd"
    "com.apple.siriinferenced"
    "com.apple.siriknowledged"
    "com.apple.assistantd"
    "com.apple.assistant_service"
    "com.apple.assistant_cdmd"

    # Media, Photos & Vision Analysis
    "com.apple.mediaanalysisd"
    "com.apple.photoanalysisd"
    "com.apple.photolibraryd"
    "com.apple.cloudphotod"
    "com.apple.mediastream.mstreamd"
    "com.apple.amp.mediasharingd"
    "com.apple.itunescloudd"

    # Spotlight Background Indexers (Keep Spotlight.app & corespotlightd enabled for Screen Sharing Cmd+Space search)
    "com.apple.corespotlightservice"
    "com.apple.managedcorespotlightd"
    "com.apple.spotlightknowledged"
    "com.apple.spotlightknowledged.importer"
    "com.apple.spotlightknowledged.updater"
    "com.apple.searchtoold"
    "com.apple.mdworker.mail"

    # Widgets, Weather, Stocks, News, HomeKit & Game Center
    "com.apple.chronod"
    "com.apple.weatherd"
    "com.apple.weather.widget"
    "com.apple.StocksKitService"
    "com.apple.newsd"
    "com.apple.homed"
    "com.apple.homeenergyd"
    "com.apple.homeeventsd"
    "com.apple.gamed"
    "com.apple.gamesaved"
    "com.apple.GameController.gamecontrolleragentd"
    "com.apple.GamePolicyAgent"

    # Safari & WebKit Background Services
    "com.apple.Safari.History"
    "com.apple.Safari.PasswordBreachAgent"
    "com.apple.Safari.SafeBrowsing.Service"
    "com.apple.SafariBookmarksSyncAgent"
    "com.apple.SafariHistoryServiceAgent"
    "com.apple.SafariLaunchAgent"
    "com.apple.SafariNotificationAgent"
    "com.apple.webkit.webpushd"

    # Analytics & Ad Tracking
    "com.apple.analyticsagent"
    "com.apple.geoanalyticsd"
    "com.apple.inputanalyticsd"
    "com.apple.ap.adprivacyd"
    "com.apple.ap.promotedcontentd"

    # Contacts, Reminders & CloudKit Sync Daemons (unneeded on headless AI server)
    "com.apple.contactsd"
    "com.apple.contacts.donation-agent"
    "com.apple.contacts.postersyncd"
    "com.apple.remindd"
    "com.apple.cloudd"
    "com.apple.cloudsettingssyncagent"
    "com.apple.icloud.findmydeviced.findmydevice-user-agent"
    "com.apple.icloud.searchpartyuseragent"
    "com.apple.icloudmailagent"
    "com.apple.icloudwebd"
    "com.apple.spindump_agent"
    "com.apple.sharingd"
    "com.apple.appstoreagent"

    # iMessage persistence, Location services, Screen recording & Marketing tips (unneeded on headless server)
    "com.apple.imdpersistence.IMDPersistenceAgent"
    "com.apple.geod"
    "com.apple.replayd"
    "com.apple.noticeboard.agent"
    "com.apple.universalaccessd"
    "com.apple.familycircled"
  ] ++ lib.optional (!radioCfg.wifi.enable) "com.apple.wifi.WiFiAgent";

  # System LaunchDaemons unnecessary on a dedicated headless inference server
  disabledSystemDaemons = [
    "com.apple.analyticsd"
    "com.apple.audioanalyticsd"
    "com.apple.biomed"
    "com.apple.gamecontrollerd"
    "com.apple.modelmanagerd"
    "com.apple.siriinferenced"
    "com.apple.suggestd"
    "com.apple.triald.system"
    "com.apple.spindump"
    "com.apple.tailspind"
    "com.apple.noticeboard.state"
    "com.apple.AppSSODaemon"
    "com.apple.mobileassetd"
    "com.apple.threadradiod"
    "com.apple.coreduetd"
  ] ++ lib.optional (!radioCfg.wifi.enable) "com.apple.airportd";

  # Process names of bloat agents to terminate if already running
  bloatProcessNames = [
    "mediaanalysisd"
    "photoanalysisd"
    "photolibraryd"
    "cloudphotod"
    "sirittsd"
    "siriactionsd"
    "siriinferenced"
    "siriknowledged"
    "Siri"
    "assistantd"
    "assistant_service"
    "assistant_cdmd"
    "intelligenceplatformd"
    "IntelligencePlatformComputeService"
    "duetexpertd"
    "knowledge-agent"
    "knowledgeconstructiond"
    "BiomeAgent"
    "biomed"
    "suggestd"
    "triald"
    "spotlightknowledged"
    "chronod"
    "WeatherWidget"
    "StocksKitService"
    "PhotosReliveWidget"
    "weatherd"
    "newsd"
    "homed"
    "gamed"
    "com.apple.Safari.SafeBrowsing.Service"
    "analyticsd"
    "contactsd"
    "remindd"
    "cloudd"
    "spindump"
    "sharingd"
    "appstoreagent"
    "IMDPersistenceAgent"
    "geod"
    "replayd"
    "nbagent"
    "universalaccessd"
    "AppSSODaemon"
    "mobileassetd"
    "familycircled"
    "threadradiod"
    "coreduetd"
  ] ++ lib.optionals (!radioCfg.wifi.enable) [ "WiFiAgent" "airportd" ];
in
{
  options.hardware.macStudio = {
    wifi.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable Wi-Fi radio on Mac Studio (false powers off en1 and disables Wi-Fi daemons).";
    };
    bluetooth.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable Bluetooth radio on Mac Studio (false powers off Bluetooth via blueutil).";
    };
  };

  config = {
    # Headless Mac Studio server configuration and kernel optimizations

    # Pure ARM64 server: skip Intel Homebrew prefix and Rosetta 2 translation daemon (oahd)
    nix-homebrew.enableRosetta = false;

  # Disable Touch ID for sudo to prevent PAM authorization hangs during SSH sessions
  security.pam.services.sudo_local.touchIdAuth = false;

  # Headless system defaults to prevent popups, animations, and background memory bloat
  system.defaults = {
    # Disable quarantine dialogs for downloaded tools and models
    LaunchServices.LSQuarantine = false;

    # Prevent automatic OS background downloads into RAM/disk cache
    SoftwareUpdate.AutomaticallyInstallMacOSUpdates = false;

    # Minimize Dock & WindowManager footprint if a GUI session is ever opened via VNC
    dock = {
      autohide = true;
      persistent-apps = [ ];
      show-recents = false;
      launchanim = false;
      expose-animation-duration = 0.0;
    };

    WindowManager = {
      GloballyEnabled = false;
      StandardHideWidgets = true;
      StageManagerHideWidgets = true;
      HideDesktop = true;
    };

    NSGlobalDomain = {
      # Disable window and UI animations to minimize WindowServer memory allocations
      NSAutomaticWindowAnimationsEnabled = false;
      NSWindowResizeTime = 0.001;
      # Disable automatic spellcheck/text-completion daemons (AppleSpell)
      NSAutomaticSpellingCorrectionEnabled = false;
    };

    CustomUserPreferences = {
      NSGlobalDomain = {
        # Disable App Nap so background compute daemons are never throttled
        NSAppSleepDisabled = true;
        NSAutomaticTextCompletionEnabled = false;
      };

      # Never pop up "Do you want to use this disk with Time Machine?" when external NVMe is plugged in
      "com.apple.TimeMachine".DoNotOfferNewDisksForBackup = true;

      # Disable Siri, Dictation, and Apple Intelligence daemons
      "com.apple.Siri" = {
        StatusMenuVisible = false;
        UserHasDeclinedEnable = true;
      };
      "com.apple.assistant.support" = {
        "Assistant Enabled" = false;
        "Dictation Enabled" = false;
      };
      "com.apple.CloudSubscriptionFeatures.optIn"."545129924" = false;

      # Avoid creating .DS_Store files on network or USB/Thunderbolt AI storage volumes
      "com.apple.desktopservices" = {
        DSDontWriteNetworkStores = true;
        DSDontWriteUSBStores = true;
      };

      # Never reopen apps/windows after reboot
      "com.apple.loginwindow".TALLogoutSavesState = false;

      # Disable desktop and notification center widgets
      "com.apple.widgets".widgetView = false;
    };

    CustomSystemPreferences = {
      # Suppress GUI crash reporter dialogs on headless server
      "com.apple.CrashReporter".DialogType = "none";
      # Disable Apple telemetry and diagnostic reporting
      "com.apple.SubmitDiagInfo".AutoSubmit = false;
      # Automatically mount external APFS/USB storage (e.g. /Volumes/StudioStorage) at headless boot
      "/Library/Preferences/SystemConfiguration/autodiskmount".AutomountDisksWithoutUserLogin = true;
    };
  };

  # Convenient authenticated reboot & memory diagnostic helpers
  environment.systemPackages = [
    pkgs.blueutil

    (pkgs.writeShellScriptBin "studio-radio" ''
      set -euo pipefail
      action="''${1:-status}"

      case "$action" in
        off)
          echo "Disabling Wi-Fi (en1)..."
          /usr/sbin/networksetup -setairportpower en1 off 2>/dev/null || true
          echo "Disabling Bluetooth..."
          ${pkgs.blueutil}/bin/blueutil -p 0 2>/dev/null || true
          echo "Wi-Fi and Bluetooth are OFF."
          ;;
        on)
          echo "Enabling Wi-Fi (en1)..."
          /usr/sbin/networksetup -setairportpower en1 on 2>/dev/null || true
          echo "Enabling Bluetooth..."
          ${pkgs.blueutil}/bin/blueutil -p 1 2>/dev/null || true
          echo "Wi-Fi and Bluetooth are ON."
          ;;
        status)
          echo "--- Radio Status ---"
          /usr/sbin/networksetup -getairportpower en1 2>/dev/null || true
          echo -n "Bluetooth Power: "
          if [ "$(${pkgs.blueutil}/bin/blueutil -p 2>/dev/null)" = "1" ]; then
            echo "On"
          else
            echo "Off"
          fi
          ;;
        *)
          echo "Usage: studio-radio [on|off|status]"
          exit 1
          ;;
      esac
    '')

    (pkgs.writeShellScriptBin "studio-reboot" ''
      set -euo pipefail
      if [ "$(/usr/bin/fdesetup isactive 2>/dev/null)" = "true" ]; then
        echo "FileVault is active. Initiating one-time authenticated restart..."
        echo "The system will automatically unlock FileVault and boot into macOS."
        sudo /usr/bin/fdesetup authrestart
      else
        echo "FileVault is inactive. Initiating normal reboot..."
        sudo /sbin/reboot
      fi
    '')

    (pkgs.writeShellScriptBin "studio-mem" ''
      set -euo pipefail
      echo "=== Mac Studio Unified Memory Report ==="
      total_bytes=$(/usr/sbin/sysctl -n hw.memsize)
      wired_limit_mb=$(/usr/sbin/sysctl -n iogpu.wired_limit_mb 2>/dev/null || echo 0)
      printf "Total Physical RAM:     %.2f GB (%d MB)\n" "$(echo "$total_bytes / 1073741824" | bc -l)" "$(( total_bytes / 1048576 ))"
      printf "Metal Wired Cap:        %.2f GB (%d MB)\n" "$(echo "$wired_limit_mb / 1024" | bc -l)" "$wired_limit_mb"
      echo ""
      /usr/bin/vm_stat | awk '
        NR==1 { split($0, a, " "); page_size=16384 }
        /Pages free/ { free=$3*16384/1073741824 }
        /Pages active/ { active=$3*16384/1073741824 }
        /Pages inactive/ { inactive=$3*16384/1073741824 }
        /Pages wired down/ { wired=$4*16384/1073741824 }
        /Pages occupied by compressor/ { comp=$5*16384/1073741824 }
        /File-backed pages/ { file=$3*16384/1073741824 }
        END {
          printf "Wired Memory:           %.2f GB\n", wired
          printf "Active Memory:          %.2f GB\n", active
          printf "Compressed Memory:      %.2f GB\n", comp
          printf "Inactive / File Cache:  %.2f GB (reclaimable by Metal/oMLX)\n", inactive
          printf "Free Memory:            %.2f GB\n", free
        }
      '
      echo ""
      non_omlx_mb=$(ps -axo rss,comm | awk '!/omlx/ {sum+=$1} END {printf "%.0f", sum/1024}')
      echo "Total non-oMLX RSS:     ''${non_omlx_mb} MB"
      echo ""
      echo "--- Top 10 Processes by RSS ---"
      ps -axo rss,user,comm | awk 'NR>1 {rss[$2":"$3]+=$1} END {for (k in rss) printf "%8.1f MB  %s\n", rss[k]/1024, k}' | sort -rn | head -n 10
    '')
  ];

  # Ensure high memory allocation ceiling (95% of RAM, matching oMLX's safety ceiling) persists across reboots
  launchd.daemons.iogpu-wired-mem-limit = {
    serviceConfig = {
      Label = "iogpu.wired-mem-limit";
      ProgramArguments = [
        "/bin/sh"
        "-c"
        ''
          mem_bytes=$(/usr/sbin/sysctl -n hw.memsize)
          # 95% of physical RAM floored to whole MiB (matches oMLX _wired_limit_suggestion_bytes)
          wired_limit_mb=$(( (mem_bytes - (mem_bytes / 20)) / 1048576 ))

          if /usr/sbin/sysctl iogpu.wired_limit_mb >/dev/null 2>&1; then
            /usr/sbin/sysctl -w iogpu.wired_limit_mb="$wired_limit_mb" || true
          elif /usr/sbin/sysctl debug.iogpu.wired_limit >/dev/null 2>&1; then
            /usr/sbin/sysctl -w debug.iogpu.wired_limit="$wired_limit_mb" || true
          elif /usr/sbin/sysctl iogpu.wired_mem_limit >/dev/null 2>&1; then
            /usr/sbin/sysctl -w iogpu.wired_mem_limit="$(( mem_bytes * 95 / 100 ))" || true
          fi
        ''
      ];
      RunAtLoad = true;
    };
  };

  system.activationScripts.postActivation.text = ''
    # 1. Sleep Suppression: Never sleep idle, disks, or display; keep Wake-on-LAN and auto-power-recovery active
    /usr/bin/pmset -a sleep 0 disablesleep 1 disksleep 0 displaysleep 0 womp 1 autorestart 1 powernap 0 proximitywake 0 || true

    # 2. Remote Access: Ensure SSH daemon is enabled
    /usr/sbin/systemsetup -setremotelogin on || true

    # 3. Radio Power Control:
    if [ "${if radioCfg.wifi.enable then "1" else "0"}" = "1" ]; then
      /usr/sbin/networksetup -setairportpower en1 on 2>/dev/null || true
    else
      /usr/sbin/networksetup -setairportpower en1 off 2>/dev/null || true
    fi

    if [ "${if radioCfg.bluetooth.enable then "1" else "0"}" = "1" ]; then
      ${pkgs.blueutil}/bin/blueutil -p 1 2>/dev/null || true
    else
      ${pkgs.blueutil}/bin/blueutil -p 0 2>/dev/null || true
    fi

    # 4. Network Tuning: Disable TCP delayed ACK for zero-jitter SSE token streaming, and raise socket buffers
    /usr/sbin/sysctl -w net.inet.tcp.delayed_ack=0 2>/dev/null || true
    /usr/sbin/sysctl -w net.inet.tcp.sendspace=262144 2>/dev/null || true
    /usr/sbin/sysctl -w net.inet.tcp.recvspace=262144 2>/dev/null || true

    # 5. Developer Tools: Authorize debuggers/profilers and add user to _developer group without GUI prompts
    /usr/sbin/DevToolsSecurity -enable || true
    /usr/sbin/dseditgroup -o edit -a "${user}" -t user _developer 2>/dev/null || true

    # 5. VRAM Allocation Ceiling: Raise Metal allocation limit to 95% of RAM immediately
    mem_bytes=$(/usr/sbin/sysctl -n hw.memsize)
    wired_limit_mb=$(( (mem_bytes - (mem_bytes / 20)) / 1048576 ))

    if /usr/sbin/sysctl iogpu.wired_limit_mb >/dev/null 2>&1; then
      /usr/sbin/sysctl -w iogpu.wired_limit_mb="$wired_limit_mb" || true
    elif /usr/sbin/sysctl debug.iogpu.wired_limit >/dev/null 2>&1; then
      /usr/sbin/sysctl -w debug.iogpu.wired_limit="$wired_limit_mb" || true
    elif /usr/sbin/sysctl iogpu.wired_mem_limit >/dev/null 2>&1; then
      /usr/sbin/sysctl -w iogpu.wired_mem_limit="$(( mem_bytes * 95 / 100 ))" || true
    fi

    # 5. Headless Memory Sweep: Disable background agents & daemons that waste unified memory
    uid=$(id -u "${user}")
    for agent in ${builtins.concatStringsSep " " disabledUserAgents}; do
      /bin/launchctl disable "user/$uid/$agent" 2>/dev/null || true
      /bin/launchctl disable "gui/$uid/$agent" 2>/dev/null || true
    done

    for daemon in ${builtins.concatStringsSep " " disabledSystemDaemons}; do
      /bin/launchctl disable "system/$daemon" 2>/dev/null || true
    done

    # Terminate any currently running instances of disabled bloat processes
    for proc in ${builtins.concatStringsSep " " bloatProcessNames}; do
      for pid in $(/usr/bin/pgrep -x "$proc" 2>/dev/null || true); do
        kill -9 "$pid" 2>/dev/null || true
      done
    done

    # Spotlight: Disable metadata indexing across all volumes on headless server (saves ~1-2GB RAM)
    touch /Volumes/StudioStorage/.metadata_never_index 2>/dev/null || true
    /usr/bin/mdutil -a -i off 2>/dev/null || true

    # Disable local APFS Time Machine snapshots that pin dirty memory pages
    /usr/bin/tmutil disablelocal 2>/dev/null || true

    # Disable background AirPlay receiver daemon
    /usr/bin/defaults write /Library/Preferences/com.apple.airplay.plist "AirPlayReceiverEnabled" -bool false 2>/dev/null || true

    # Turn off automatic background software update downloads into RAM/disk cache
    /usr/sbin/softwareupdate --schedule off 2>/dev/null || true
  '';
  };
}
