def paste [mime: string] {
  ^timeout 5 wl-paste -n -t $mime e> /dev/null | into binary
}

def main [] {
  if $env.CLIPBOARD_STATE? != 'data' { return }
  let selection = $in | into binary
  let uris = $selection | decode utf-8 | lines
  if ($uris | length) != 1 { return }

  # Use the URI only to identify WeChat. Never read a file from the clipboard.
  let parts = $uris.0 | split row '/xwechat_files/'
  if ($parts | length) != 2 or ($parts.0 | url decode) != $"file://($env.HOME)" { return }
  if ($parts.1 | split row '/' | skip 1 | take 2) != [temp RWTemp] { return }

  # The selection can disappear or change at any point during conversion.
  try {
    let image = paste 'image/png'
    if not ($image | bytes starts-with ('BM' | into binary)) { return }
    let png = $image
      | ^timeout 10 ffmpeg -v error -f image2pipe -c:v bmp -i pipe:0 -frames:v 1 -c:v png -f image2pipe pipe:1
      | into binary
    if not ($png | is-empty) and (paste 'text/uri-list') == $selection {
      $png | ^timeout 5 wl-copy -t image/png
    }
  }
}
