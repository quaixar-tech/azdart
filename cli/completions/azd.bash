# bash completion for azd CLI
_azd() {
  local cur prev commands
  COMPREPLY=()
  cur="${COMP_WORDS[COMP_CWORD]}"
  prev="${COMP_WORDS[COMP_CWORD-1]}"

  commands="init case genesis verify verify-e01 verify-raw logs session profile report signature vm ai mount mode killswitch setup status version help"

  case "$prev" in
    azd)
      COMPREPLY=( $(compgen -W "$commands" -- "$cur") )
      ;;
    case)
      COMPREPLY=( $(compgen -W "create list close seal verify-seal status" -- "$cur") )
      ;;
    vm)
      COMPREPLY=( $(compgen -W "start stop freeze list" -- "$cur") )
      ;;
    ai)
      COMPREPLY=( $(compgen -W "analyze ask report download" -- "$cur") )
      ;;
    setup)
      COMPREPLY=( $(compgen -W "gpu vm ai gpg install" -- "$cur") )
      ;;
    logs)
      COMPREPLY=( $(compgen -W "verify show" -- "$cur") )
      ;;
    session)
      COMPREPLY=( $(compgen -W "replay status" -- "$cur") )
      ;;
    report)
      COMPREPLY=( $(compgen -W "generate" -- "$cur") )
      ;;
    profile)
      COMPREPLY=( $(compgen -W "list set show" -- "$cur") )
      ;;
    generate)
      COMPREPLY=( $(compgen -W "--case --lang" -- "$cur") )
      ;;
    --lang)
      COMPREPLY=( $(compgen -W "es en" -- "$cur") )
      ;;
    set)
      COMPREPLY=( $(compgen -W "disk-analysis memory-analysis malware-sandbox network-forensics mobile-forensics" -- "$cur") )
      ;;
    gpu)
      COMPREPLY=( $(compgen -W "nvidia amd" -- "$cur") )
      ;;
    download)
      COMPREPLY=( $(compgen -W "codellama:13b mistral:7b" -- "$cur") )
      ;;
    --type)
      COMPREPLY=( $(compgen -W "ransomware malware fraud intrusion general disk memory network mobile" -- "$cur") )
      ;;
    --export)
      COMPREPLY=( $(compgen -W "e01 aff4 raw" -- "$cur") )
      ;;
    *)
      if [[ "$cur" == -* ]]; then
        COMPREPLY=( $(compgen -W "--id --type --export --hash --evidence --case --date --preserve --quiet --help" -- "$cur") )
      fi
      ;;
  esac
}

complete -F _azd azd
