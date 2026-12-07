#!/bin/sh
# GBM launcher. Connector and mode are Kodi settings, written into the
# writable profile before exec. This program does not read janus.* options.
#
# Arguments are never joined into one string. The upstream kodi shell
# launcher does that, and when HOME is empty it also sets KODI_DATA to
# /.kodi. Kodi itself uses /root/.kodi in that case, so this script execs
# the GBM binary and exports the profile it documented.
set -eu

binary=@binary@
python=@python@

connector=${KODI_GBM_CONNECTOR-}
mode=${KODI_GBM_MODE-}

# Rotate original arguments to the end and drop the ones this script owns.
# `n` counts arguments that have not been classified yet. Checking $# would
# also see arguments already rotated to the end, so a missing --connector
# value could be taken from a kept argument. A lone -- ends this scan, so a
# later file name that looks like --mode is not consumed.
n=$#
while [ "$n" -gt 0 ]; do
  case "$1" in
    --)
      while [ "$n" -gt 0 ]; do
        set -- "$@" "$1"
        shift
        n=$((n - 1))
      done
      ;;
    --connector)
      if [ "$n" -lt 2 ] || [ -z "$2" ]; then
        echo "kodi-gbm: --connector needs a value" >&2
        exit 1
      fi
      connector=$2
      shift 2
      n=$((n - 2))
      ;;
    --connector=*)
      connector=${1#--connector=}
      if [ -z "$connector" ]; then
        echo "kodi-gbm: --connector needs a value" >&2
        exit 1
      fi
      shift
      n=$((n - 1))
      ;;
    --mode)
      if [ "$n" -lt 2 ] || [ -z "$2" ]; then
        echo "kodi-gbm: --mode needs WIDTHxHEIGHT@RATE" >&2
        exit 1
      fi
      mode=$2
      shift 2
      n=$((n - 2))
      ;;
    --mode=*)
      mode=${1#--mode=}
      if [ -z "$mode" ]; then
        echo "kodi-gbm: --mode needs WIDTHxHEIGHT@RATE" >&2
        exit 1
      fi
      shift
      n=$((n - 1))
      ;;
    *)
      set -- "$@" "$1"
      shift
      n=$((n - 1))
      ;;
  esac
done

# GBM refuses to start when a window manager environment is set.
unset DISPLAY
unset WAYLAND_DISPLAY

map_connector() {
  case "$1" in
    hdmi | hdmi0) printf '%s\n' HDMI-A-1 ;;
    hdmi1) printf '%s\n' HDMI-A-2 ;;
    hdmi2) printf '%s\n' HDMI-A-3 ;;
    vga | vga0) printf '%s\n' VGA-1 ;;
    dp | dp0) printf '%s\n' DP-1 ;;
    dp1) printf '%s\n' DP-2 ;;
    *-*)
      case "$1" in
        -* | *[!A-Za-z0-9-]*)
          echo "kodi-gbm: unsupported connector '$1'" >&2
          echo "kodi-gbm: use hdmi, hdmi0, hdmi1, vga, dp, or a DRM name such as HDMI-A-1" >&2
          exit 1
          ;;
        *)
          printf '%s\n' "$1"
          ;;
      esac
      ;;
    *)
      echo "kodi-gbm: unsupported connector '$1'" >&2
      echo "kodi-gbm: use hdmi, hdmi0, hdmi1, vga, dp, or a DRM name such as HDMI-A-1" >&2
      exit 1
      ;;
  esac
}

# Decimal, not printf %d: a leading zero would be read as octal.
strip_zeros() {
  s=$1
  while :; do
    case $s in
      0) break ;;
      0*) s=${s#0} ;;
      *) break ;;
    esac
  done
  [ -n "$s" ] || s=0
  printf '%s\n' "$s"
}

pad() {
  s=$1
  want=$2
  while [ "${#s}" -lt "$want" ]; do
    s=0$s
  done
  printf '%s\n' "$s"
}

encode_mode() {
  case "$1" in
    DESKTOP) printf '%s\n' DESKTOP ;;
    *x*@*)
      width=${1%%x*}
      rest=${1#*x}
      height=${rest%%@*}
      rate=${rest#*@}
      case "$width$height$rate" in
        *[!0-9]*)
          echo "kodi-gbm: mode must be WIDTHxHEIGHT@RATE with an integer hertz, got '$1'" >&2
          exit 1
          ;;
      esac
      [ -n "$width" ] && [ -n "$height" ] && [ -n "$rate" ] || {
        echo "kodi-gbm: mode must be WIDTHxHEIGHT@RATE with an integer hertz, got '$1'" >&2
        exit 1
      }
      width=$(strip_zeros "$width") || exit 1
      height=$(strip_zeros "$height") || exit 1
      rate=$(strip_zeros "$rate") || exit 1
      # GetStringFromResolution stores WWWWWHHHHHRRR.RRRRRpstd.
      if [ "${#width}" -gt 5 ] || [ "${#height}" -gt 5 ] || [ "${#rate}" -gt 3 ]; then
        echo "kodi-gbm: mode width and height must be 0..99999 and rate 0..999, got '$1'" >&2
        exit 1
      fi
      width=$(pad "$width" 5) || exit 1
      height=$(pad "$height" 5) || exit 1
      rate=$(pad "$rate" 3) || exit 1
      printf '%s%s%s.00000pstd\n' "$width" "$height" "$rate"
      ;;
    *)
      echo "kodi-gbm: mode must be WIDTHxHEIGHT@RATE with an integer hertz, got '$1'" >&2
      exit 1
      ;;
  esac
}

monitor=''
screenmode=''
# Command substitution runs in a subshell. dash does not abort on a failing
# assignment under set -e, so a rejected connector would otherwise be ignored.
if [ -n "$connector" ]; then
  monitor=$(map_connector "$connector") || exit 1
fi
if [ -n "$mode" ]; then
  screenmode=$(encode_mode "$mode") || exit 1
elif [ -n "$connector" ]; then
  # A connector with no mode follows the sink EDID.
  screenmode=DESKTOP
fi

# Same order as CSettingsComponent: KODI_DATA, then $HOME/.kodi, then
# /root/.kodi. Export it so the binary cannot disagree with the file we write.
if [ -n "${KODI_DATA-}" ]; then
  profile=$KODI_DATA
elif [ -n "${HOME-}" ]; then
  profile=$HOME/.kodi
else
  profile=/root/.kodi
fi
export KODI_DATA=$profile

portable=0
skip_profile=0
for arg in "$@"; do
  case "$arg" in
    -p | --portable) portable=1 ;;
    -v | --version | -h | --help) skip_profile=1 ;;
  esac
done

# --version and --help must not touch the profile. Connector and mode are
# still validated above, so a bad value fails before exec. --portable stores
# its profile under the install prefix, which this package does not write.
# Parse before editing. An ill-formed file is left untouched, because Kodi
# deletes guisettings.xml when TinyXML cannot read it. The edit is textual
# and skips comments, so a comment is not a setting and is not dropped.
if [ "$skip_profile" -eq 0 ] && [ "$portable" -eq 0 ] && { [ -n "$monitor" ] || [ -n "$screenmode" ]; }; then
  @mkdir@ -p "$profile/userdata"
  KODI_GBM_MONITOR=$monitor KODI_GBM_SCREENMODE=$screenmode \
    "$python" - "$profile/userdata/guisettings.xml" <<'PY'
import os
import sys
import tempfile
import xml.etree.ElementTree as ET

path = sys.argv[1]
pairs = []
monitor = os.environ.get("KODI_GBM_MONITOR", "")
screenmode = os.environ.get("KODI_GBM_SCREENMODE", "")
if monitor:
    pairs.append(("videoscreen.monitor", monitor))
if screenmode:
    pairs.append(("videoscreen.screenmode", screenmode))

def fail(message):
    sys.stderr.write(message + "\n")
    raise SystemExit(1)

def xml_text(value):
    return value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")

def find_attr(tag, name):
    # XML allows whitespace around '='. Quoted values are not attributes.
    # Kodi reads the first attribute of a given name.
    i = 0
    quote = None
    while i < len(tag):
        c = tag[i]
        if quote:
            if c == quote:
                quote = None
            i += 1
            continue
        if c in "\"'":
            quote = c
            i += 1
            continue
        if tag.startswith(name, i):
            before = i == 0 or tag[i - 1] in " \t\r\n</"
            k = i + len(name)
            if before:
                while k < len(tag) and tag[k] in " \t\r\n":
                    k += 1
                if k < len(tag) and tag[k] == "=":
                    k += 1
                    while k < len(tag) and tag[k] in " \t\r\n":
                        k += 1
                    if k < len(tag) and tag[k] in "\"'":
                        q = tag[k]
                        end = tag.find(q, k + 1)
                        if end < 0:
                            fail(
                                "kodi-gbm: cannot read %s: unclosed %s attribute"
                                % (path, name)
                            )
                        return i, end + 1, tag[k + 1 : end]
        i += 1
    return None

def attr_value(tag, name):
    found = find_attr(tag, name)
    if found is None:
        return None
    return found[2]

def set_default_false(tag_body):
    found = find_attr(tag_body, "default")
    if found is None:
        return tag_body + ' default="false"'
    name_at, value_end, _value = found
    return tag_body[:name_at] + 'default="false"' + tag_body[value_end:]

def is_named(tag, name):
    inner = tag[1:-1].strip()
    if inner.startswith("/"):
        inner = inner[1:].lstrip()
    if not inner.startswith(name):
        return False
    rest = inner[len(name) :]
    return rest == "" or rest[0] in " \t\r\n/>"

def skip_markup(text, i):
    if text.startswith("<!--", i):
        end = text.find("-->", i + 4)
        if end < 0:
            fail("kodi-gbm: cannot read %s: unclosed comment" % path)
        return end + 3
    if text.startswith("<![CDATA[", i):
        end = text.find("]]>", i + 9)
        if end < 0:
            fail("kodi-gbm: cannot read %s: unclosed CDATA" % path)
        return end + 3
    if text.startswith("<?", i):
        end = text.find("?>", i + 2)
        if end < 0:
            fail("kodi-gbm: cannot read %s: unclosed declaration" % path)
        return end + 2
    if text.startswith("<!", i):
        j = i + 2
        quote = None
        depth = 0
        while j < len(text):
            c = text[j]
            if quote:
                if c == quote:
                    quote = None
                j += 1
                continue
            if c in "\"'":
                quote = c
                j += 1
                continue
            if c == "[":
                depth += 1
            elif c == "]" and depth:
                depth -= 1
            elif c == ">" and depth == 0:
                return j + 1
            j += 1
        fail("kodi-gbm: cannot read %s: unclosed declaration" % path)
    return None

def read_tag(text, i):
    j = i + 1
    quote = None
    self_close = False
    while j < len(text):
        c = text[j]
        if quote:
            if c == quote:
                quote = None
            j += 1
            continue
        if c in "\"'":
            quote = c
            j += 1
            continue
        if c == "/":
            k = j + 1
            while k < len(text) and text[k] in " \t\r\n":
                k += 1
            if k < len(text) and text[k] == ">":
                self_close = True
            j += 1
            continue
        if c == ">":
            return text[i : j + 1], j + 1, self_close
        j += 1
    fail("kodi-gbm: cannot read %s: unclosed tag" % path)

def scan_tags(text, i=0):
    while i < len(text):
        if text[i] != "<":
            i += 1
            continue
        skipped = skip_markup(text, i)
        if skipped is not None:
            i = skipped
            continue
        tag, nxt, self_close = read_tag(text, i)
        yield i, nxt, tag, self_close
        i = nxt

def render_setting(tag, self_close, value):
    body = tag[:-1]
    if self_close:
        body = body.rstrip()
        if body.endswith("/"):
            body = body[:-1].rstrip()
    return set_default_false(body) + ">" + xml_text(value) + "</setting>"

def matching_close(text, i):
    depth = 1
    for start, end, tag, self_close in scan_tags(text, i):
        if tag.startswith("</"):
            depth -= 1
            if depth == 0:
                return start, end
        elif not self_close:
            depth += 1
    fail("kodi-gbm: cannot read %s: unclosed setting" % path)

def replace_setting(text, setting_id, value):
    # Kodi reads only direct children of <settings>, not a nested copy and
    # not a copy inside a comment.
    depth = 0
    for start, end, tag, self_close in scan_tags(text):
        if tag.startswith("</"):
            depth -= 1
            if depth < 0:
                fail("kodi-gbm: cannot read %s: unbalanced tag" % path)
            continue
        if (
            depth == 1
            and is_named(tag, "setting")
            and attr_value(tag, "id") == setting_id
        ):
            rendered = render_setting(tag, self_close, value)
            if self_close:
                return text[:start] + rendered + text[end:]
            close_at, close_end = matching_close(text, end)
            return text[:start] + rendered + text[close_end:]
        if not self_close:
            depth += 1
    return None

def insert_setting(text, setting_id, value):
    depth = 0
    close_at = None
    for start, end, tag, self_close in scan_tags(text):
        if tag.startswith("</"):
            if depth == 1 and is_named(tag, "settings"):
                close_at = start
            depth -= 1
            continue
        if not self_close:
            depth += 1
    if close_at is None:
        fail("kodi-gbm: %s is not a Kodi settings file" % path)
    rendered = '<setting id="%s" default="false">%s</setting>' % (
        setting_id,
        xml_text(value),
    )
    return text[:close_at] + "\n    " + rendered + "\n" + text[close_at:]

def expand_root(text):
    for start, end, tag, self_close in scan_tags(text):
        if tag.startswith("</") or not is_named(tag, "settings"):
            continue
        if not self_close:
            return text
        body = tag[:-1].rstrip()
        if body.endswith("/"):
            body = body[:-1].rstrip()
        return text[:start] + body + "></settings>" + text[end:]
    fail("kodi-gbm: %s is not a Kodi settings file" % path)

existed = os.path.exists(path)
if existed:
    try:
        text = open(path, "rb").read().decode("utf-8")
    except (OSError, UnicodeError) as exc:
        fail("kodi-gbm: cannot read %s: %s" % (path, exc))
    if text.startswith("\ufeff"):
        text = text[1:]
    try:
        root = ET.fromstring(text.encode("utf-8"))
    except ET.ParseError as exc:
        fail("kodi-gbm: cannot read %s: %s" % (path, exc))
    if root.tag != "settings":
        fail("kodi-gbm: %s is not a Kodi settings file" % path)
    # Kodi 22 loads settings versions 0 through 4. A missing version counts
    # as 0. Versions below 4 are migrated by Kodi, so the number stays as
    # it is. A newer version makes Load fail and CSettings::Reset deletes
    # guisettings.xml. Refuse that, and a non-integer version, before writing.
    version = root.get("version")
    if version is not None and (not version.isdigit() or int(version) > 4):
        fail(
            "kodi-gbm: %s is settings version %s, expected 0 through 4"
            % (path, version)
        )
    text = expand_root(text)
    for setting_id, value in pairs:
        updated = replace_setting(text, setting_id, value)
        text = insert_setting(text, setting_id, value) if updated is None else updated
    file_mode = os.stat(path).st_mode & 0o777
else:
    # A new file has nothing to migrate. Kodi 22 writes version 4.
    lines = ['<?xml version="1.0" encoding="UTF-8"?>', '<settings version="4">']
    for setting_id, value in pairs:
        lines.append(
            '    <setting id="%s" default="false">%s</setting>'
            % (setting_id, xml_text(value))
        )
    lines.append("</settings>")
    text = "\n".join(lines) + "\n"
    file_mode = 0o644

directory = os.path.dirname(path)
fd, tmp = tempfile.mkstemp(prefix=".guisettings.", suffix=".tmp", dir=directory)
try:
    with os.fdopen(fd, "wb") as fh:
        fh.write(text.encode("utf-8"))
        fh.flush()
        os.fsync(fh.fileno())
    os.chmod(tmp, file_mode)
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
PY
  unset KODI_GBM_MONITOR KODI_GBM_SCREENMODE
fi

# This build has ALSA and the EGL interfaces only. Passing Pulse, PipeWire,
# OSS, sndio, ALSA+PULSE, or GLX makes Kodi exit 0 before it opens a window.
# Leave those values unset so the built-in ALSA sink and the default EGL
# interface are used. One word each, appended after parsing.
case "${KODI_AE_SINK-}" in
  '') ;;
  ALSA) set -- "$@" --audio-backend=alsa ;;
  *)
    echo "kodi-gbm: KODI_AE_SINK=$KODI_AE_SINK is not built; using ALSA" >&2
    ;;
esac
case "${KODI_GL_INTERFACE-}" in
  '') ;;
  EGL) set -- "$@" --gl-interface=egl ;;
  EGL_PB) set -- "$@" --gl-interface=egl-pb ;;
  *)
    echo "kodi-gbm: KODI_GL_INTERFACE=$KODI_GL_INTERFACE is not built; using the default" >&2
    ;;
esac

if [ "$skip_profile" -eq 1 ]; then
  exec "$binary" "$@"
fi

# Exit 65 asks for a restart. Five exits, with a pause between them, cover
# applying a resolution. A binary that always exits 65 then stops, and
# kodi-standalone sees that final 65.
restarts=0
while :; do
  set +e
  "$binary" "$@"
  ret=$?
  set -e
  if [ "$ret" -ne 65 ]; then
    exit "$ret"
  fi
  restarts=$((restarts + 1))
  if [ "$restarts" -ge 5 ]; then
    echo "kodi-gbm: exited 65 five times; not restarting again" >&2
    exit 65
  fi
  @sleep@ 1
done
