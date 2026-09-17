vim9script

import autoload 'chopsticks/ui/icons.vim'
import autoload 'chopsticks/ui/text.vim'

const ZINDEX = 30
const MAX_WIDTH = 40
const MIN_WIDTH = 12
const HOLD_MS = 1500

var labels: dict<number> = {}
var hold_timer = 0
var busy = false

def Wanted(id: number): bool
  var buf = winbufnr(id)
  if buf <= 0
    return false
  endif
  var kind = getbufvar(buf, '&buftype')
  return kind ==# '' || kind ==# 'terminal' || kind ==# 'help'
enddef

def Text(id: number, width: number): string
  var buf = winbufnr(id)
  var name = bufname(buf)
  var label = icons.FileIcon(name)
    .. (empty(name) ? '[No Name]' : fnamemodify(name, ':t'))
  if getbufvar(buf, '&modified')
    label ..= ' [+]'
  endif
  return ' ' .. text.Truncate(label, min([MAX_WIDTH, width - 2])) .. ' '
enddef

def Show(id: number): bool
  var pos = win_screenpos(id)
  var width = winwidth(id)
  if pos == [0, 0] || width < MIN_WIDTH
    return false
  endif
  var body = Text(id, width)
  var column = pos[1] + width - strwidth(body)
  var group = id == win_getid() ? 'ChopWinLabel' : 'ChopWinLabelNC'
  var key = string(id)
  if labels->has_key(key) && !empty(popup_getpos(labels[key]))
    popup_settext(labels[key], body)
    popup_move(labels[key], {line: pos[0], col: max([1, column])})
    popup_setoptions(labels[key], {highlight: group})
    return true
  endif
  labels[key] = popup_create(body, {
    line: pos[0],
    col: max([1, column]),
    zindex: ZINDEX,
    highlight: group,
    mapping: false,
    wrap: false,
    })
  return true
enddef

def Prune(live: list<string>)
  for key in keys(labels)
    var tab = win_id2tabwin(str2nr(key))[0]
    if index(live, key) < 0 && (tab == 0 || tab == tabpagenr())
      popup_close(labels[key])
      remove(labels, key)
    endif
  endfor
enddef

export def Refresh()
  if busy || hold_timer == 0
    return
  endif
  var labelable = range(1, winnr('$'))->filter((_, nr) => Wanted(win_getid(nr)))
  busy = true
  try
    var live: list<string> = []
    for nr in len(labelable) < 2 ? [] : labelable
      var id = win_getid(nr)
      if Show(id)
        live->add(string(id))
      endif
    endfor
    Prune(live)
  finally
    busy = false
  endtry
enddef

export def Flash()
  timer_stop(hold_timer)
  hold_timer = timer_start(HOLD_MS, (_) => {
    hold_timer = 0
    Prune([])
  })
  Refresh()
enddef
