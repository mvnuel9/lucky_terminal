-- Thème Mvnuel pour WezTerm (généré par Lucky Terminal).
local wezterm = require 'wezterm'

return {
  font = wezterm.font('Roboto Mono for Powerline'),
  font_size = 14.0,
  color_scheme = 'Mvnuel (Lucky Terminal)',
  color_schemes = {
    ['Mvnuel (Lucky Terminal)'] = {
      foreground = '#F0DFC0',
      background = '#1A1210',
      cursor_bg = '#E0A040',
      cursor_fg = '#1A1210',
      ansi = { '#251810', '#D44040', '#7AC050', '#E0A040', '#888070', '#E0855A', '#60C8D0', '#F0DFC0' },
      brights = { '#3A2A20', '#FF6060', '#A8C870', '#E0A840', '#C08040', '#D4A060', '#8CDCE4', '#FFF8F0' },
    },
  },
}
