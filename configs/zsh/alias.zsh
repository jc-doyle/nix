# ALIASES
alias A="cat -s $ZDOTDIR/alias.zsh"

# Key Files
alias todo='nvim ~/university/TODO.md'
alias hist='nvim $HISTFILE'
alias af='nvim $ZDOTDIR/alias.zsh'
alias al='nvim $ZDOTDIR/alias.zsh'
alias ki='nvim ~/.config/kitty/kitty.conf'
alias zs='nvim $ZDOTDIR/settings.zsh'
alias ze='nvim ~/nix/modules/home/develop.nix'
alias lfrc='nvim ~/.config/lf/lfrc'
alias ni='nvim ~/.config/niri/config.kdl'

# Utilities
alias s="kitty +kitten ssh"
alias doc="~/.local/share/pandoc/newdoc/newdoc.py"
alias con="nmcli dev wifi con"
alias ls='ls -A --color=auto --format=vertical -X --group-directories-first'
alias gf='git status'
alias rsync='rsync --info=progress2'
alias m='mysql -uroot --auto-rehash'
alias poweroff='systemctl poweroff'

# Fonts
alias fonts='fc-list -f "%{family[0]} - %{style}\n" | sort | uniq | fzf'

# Browser Apps
alias diagram='helium-browser --app="https://app.diagrams.net"'
alias docs='helium-browser --app="https://docs.google.com/document/u/0/"'
alias sheets='helium-browser --app="https://docs.google.com/spreadsheets/"'
alias figma='helium-browser --app="https://www.figma.com/"'
alias rss='helium-browser --app="http://192.168.88.121:7070/"'

# Npm
alias npi="npm install -g"

# Hledger
alias hl='hledger --color=always --pretty=yes'
alias income-statement='hl is --tree'
alias balance-sheet='hl bs --tree'

# Pi
alias p='isolate pi'
