#!/usr/bin/env python3
"""Swipes with three fingers, as they happen: niri tells of a new workspace only once the fingers are up.

Reads touchpads and nothing else, with libinput's own tool, which needs the group "input". Prints for Swipe.qml:
  natural 1          whether niri turns the directions around
  b                  three fingers began
  u SECONDS DX DY    and moved, without acceleration, which is what niri counts
  e SECONDS          and are up
or, and then it stops:  no touchpad | no tool | no access
"""
import ctypes, glob, os, re, shutil, signal, subprocess, sys

NIRI = os.path.expanduser('~/.config/niri/')
# Lines of the same kind in a row are numbered, before the time.
LINE = re.compile(r'GESTURE_SWIPE_(BEGIN|UPDATE|END)\s+(?:\d+\s+)?\+?([\d.]+)s\s+3\b(?:.*\(\s*(-?[\d.]+)/\s*(-?[\d.]+) unaccelerated\))?')


def touchpads():
    for path in glob.glob('/run/udev/data/c13:*'):
        minor = int(path.rsplit(':', 1)[1])
        with open(path) as f:
            if minor >= 64 and 'E:ID_INPUT_TOUCHPAD=1' in f.read():
                yield f'/dev/input/event{minor - 64}'


def natural():
    """As in niri's settings, of which the last one counts."""
    found = False
    for name in ('config.kdl', 'dms/input.kdl', 'local.kdl'):
        try:
            with open(NIRI + name) as f:
                text = re.sub(r'(?m)/-.*$|//.*$', '', f.read())
        except OSError:
            continue
        for block in re.findall(r'\btouchpad\s*\{([^}]*)\}', text):
            said = re.search(r'\bnatural-scroll\b[ \t]*(false|#false)?', block)
            if said:
                found = not said[1]
    return found


def say(*words):
    print(*words, flush=True)


def main():
    pads = list(touchpads())
    if not pads:
        return say('no touchpad')
    if not shutil.which('libinput'):
        return say('no tool')
    if not all(os.access(pad, os.R_OK) for pad in pads):
        return say('no access')
    say('natural', int(natural()))
    libc = ctypes.CDLL(None)
    reader = subprocess.Popen(['libinput', 'debug-events', *(word for pad in pads for word in ('--device', pad))], stdin=subprocess.DEVNULL,
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1,
                              preexec_fn=lambda: libc.prctl(1, signal.SIGTERM))  # it goes when this does
    for line in reader.stdout:
        found = 'GESTURE_SWIPE' in line and LINE.search(line)
        if not found:
            continue
        kind, seconds, dx, dy = found.groups()
        if kind == 'BEGIN':
            say('b')
        elif kind == 'END':
            say('e', seconds)
        elif dy:
            say('u', seconds, dx, dy)
    sys.exit(1)  # the touchpad went away


if __name__ == '__main__':
    main()
