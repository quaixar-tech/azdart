#compdef azd

_azd() {
  local -a commands
  commands=(
    'init:Interactive case setup wizard'
    'case:Case management (create, list, close, seal, status)'
    'genesis:Generate system identity certificate'
    'verify:Evidence verification and integrity checks'
    'verify-e01:Verify EnCase E01 image independently'
    'verify-raw:Verify raw/dd image hash'
    'logs:Hash-chained log verification (verify, show)'
    'session:Session player (replay, status)'
    'profile:Forensic profile management (list, set, show)'
    'report:Generate expert report from case data'
    'signature:System signature (composite hash for reports)'
    'vm:Forensic VM management (start, stop, freeze)'
    'ai:Local AI assistant (analyze, ask, report)'
    'mount:Mount disk (respects current mode)'
    'mode:Switch operation mode (forensic/repair)'
    'killswitch:VPN/Tor kill switch'
    'setup:Hardware and software configuration'
    'status:System integrity status'
    'version:Version and system hash'
    'help:Show help'
  )

  _arguments -C \
    '1:command:->command' \
    '*::arg:->args'

  case "$state" in
    command)
      _describe 'azd command' commands
      ;;
    args)
      case "${words[1]}" in
        case)
          local -a case_cmds
          case_cmds=(
            'create:Create a new forensic case'
            'list:List all cases'
            'close:Close and seal a case'
            'seal:Generate cryptographic case seal'
            'verify-seal:Verify a case seal'
            'status:Show case details'
          )
          _describe 'case subcommand' case_cmds
          ;;
        vm)
          local -a vm_cmds
          vm_cmds=(
            'start:Start a forensic VM'
            'stop:Stop a running VM'
            'freeze:Freeze VM as evidence'
            'list:List running VMs'
          )
          _describe 'vm subcommand' vm_cmds
          ;;
        ai)
          local -a ai_cmds
          ai_cmds=(
            'analyze:Analyze a file with local AI'
            'ask:Ask the forensic AI assistant'
            'report:Generate case report draft'
            'download:Download an AI model'
          )
          _describe 'ai subcommand' ai_cmds
          ;;
        setup)
          local -a setup_cmds
          setup_cmds=(
            'gpu:Configure GPU acceleration'
            'vm:Enable a forensic VM template'
            'ai:Download AI model'
            'gpg:Initialize GPG key for signing'
            'install:Install Azdart on SSD with LUKS2'
          )
          _describe 'setup subcommand' setup_cmds
          ;;
        logs)
          local -a logs_cmds
          logs_cmds=(
            'verify:Verify hash chain integrity of a log file'
            'show:Show chained log entries for a date'
          )
          _describe 'logs subcommand' logs_cmds
          ;;
        session)
          local -a session_cmds
          session_cmds=(
            'replay:Replay session timeline'
            'status:Show current recording status'
          )
          _describe 'session subcommand' session_cmds
          ;;
        profile)
          local -a profile_cmds
          profile_cmds=(
            'list:Show available forensic profiles'
            'set:Apply a forensic profile'
            'show:Show active profile'
          )
          _describe 'profile subcommand' profile_cmds
          ;;
        report)
          local -a report_cmds
          report_cmds=(
            'generate:Generate expert report from case data'
          )
          _describe 'report subcommand' report_cmds
          ;;
      esac
      ;;
  esac
}

_azd "$@"
