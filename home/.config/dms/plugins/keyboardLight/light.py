#!/usr/bin/env python3
"""The keyboard in the theme's colour, for as long as no other program wants it.  light.py, kept running by Addon.qml

Reads lines:  #rrggbb smooth    the colour, gliding there; or "rough", at once
              again             after sleep, when the keyboard may have forgotten its colour
              take              takes it back from whoever has it
Prints who has it: theme, a program's name, or left (a command set a colour and is gone).

Another program that opens the light gets it at once. When it closes, the theme's colour comes back. What a short command
set stays until the theme's colour changes. In between this sleeps: the kernel wakes it, nothing is polled.
"""
import colorsys, ctypes, json, os, select, struct, sys, time

LIGHT = os.path.realpath('/sys/class/leds/asus::kbd_backlight/kbd_rgb_mode')
STATE = (os.environ.get('XDG_RUNTIME_DIR') or '/tmp') + '/keyboardLight.json'  # outlives a restart of Dux, not a logout
GLIDE, STEP = 0.8, 0.025  # seconds
SHORT = 2  # a program that is gone this soon after it took the light was a command
KNOWN = ('openrgb', 'asusd')  # programs for lights, for when root's open files cannot be seen
IN_OPEN = 0x20


def comm(pid):
    with open(f'/proc/{pid}/comm') as f:
        return f.read().strip()


def born(pid):
    with open(f'/proc/{pid}/stat') as f:
        return f.read().rsplit(')', 1)[1].split()[19]


def others():
    """Every other process, the newest first."""
    return sorted((int(p) for p in os.listdir('/proc') if p.isdigit() and int(p) != os.getpid()), reverse=True)


def has_open(pid):
    try:
        with os.scandir(f'/proc/{pid}/fd') as files:
            for file in files:
                try:
                    if os.readlink(file.path) == LIGHT:
                        return True
                except OSError:
                    pass
    except OSError:
        pass
    return False


def who(first=None):
    """The program that has the light open right now, or one that is known for lights."""
    pids = others()
    for pid in ([first] if first else []) + pids:
        if has_open(pid):
            return pid
    for pid in pids:
        try:
            if comm(pid).lower().startswith(KNOWN):
                return pid
        except OSError:
            pass


def newer_me(pid):
    """Whether it is this program, started again."""
    try:
        with open(f'/proc/{pid}/cmdline', 'rb') as f:
            return os.path.abspath(__file__).encode() in f.read().split(b'\0')
    except OSError:
        return False


class Keyboard:
    def __init__(self):
        # Kept open, so whoever else opens it is not us. Its folder is watched, as nobody may read the file itself.
        self.light = os.open(LIGHT, os.O_WRONLY | os.O_CLOEXEC)
        libc = ctypes.CDLL(None, use_errno=True)
        self.watch = libc.inotify_init1(os.O_CLOEXEC | os.O_NONBLOCK)
        if self.watch < 0 or libc.inotify_add_watch(self.watch, os.path.dirname(LIGHT).encode(), IN_OPEN) < 0:
            sys.exit('cannot watch the light: ' + os.strerror(ctypes.get_errno()))
        self.poll = select.poll()
        self.poll.register(self.watch, select.POLLIN)
        self.poll.register(0, select.POLLIN)
        self.want = self.now = self.glide = self.said = None  # colours are as on a screen, 0 to 1
        self.pid = self.pidfd = None
        self.left, self.since = False, 0
        self.restore()

    def restore(self):
        try:
            with open(STATE) as f:
                old = json.load(f)
            self.want, self.now, self.left, self.since = old['want'], old['now'], old['left'], old['since']
            if old['pid'] and born(old['pid']) == old['born']:
                self.hold(old['pid'])
        except (OSError, ValueError, KeyError, IndexError):
            pass
        if not self.pid:
            pid = next((p for p in others() if has_open(p) and not newer_me(p)), None)
            if pid:
                self.since = time.monotonic()
                self.hold(pid)

    def save(self):
        try:
            state = {'want': self.want, 'now': self.now, 'left': self.left, 'since': self.since, 'pid': self.pid,
                     'born': born(self.pid) if self.pid else None}
            with open(STATE + '.new', 'w') as f:
                json.dump(state, f)
            os.replace(STATE + '.new', STATE)
            said = comm(self.pid) if self.pid else 'left' if self.left else 'theme'
        except (OSError, IndexError):
            return  # it is ending just now, and the next event tells
        if said != self.said:
            self.said = said
            print(said, flush=True)

    def hold(self, pid):
        self.release()
        try:
            self.pidfd = os.pidfd_open(pid)
        except OSError:
            self.left = True
            return
        self.pid, self.left = pid, False
        self.poll.register(self.pidfd, select.POLLIN)

    def release(self):
        if self.pidfd is not None:
            self.poll.unregister(self.pidfd)
            os.close(self.pidfd)
        self.pid = self.pidfd = None
        self.left = False

    def opened(self):
        """Somebody else has opened the light."""
        self.glide = self.now = None
        pid = who(self.pid)
        if pid and newer_me(pid):
            sys.exit()
        if pid:
            if pid != self.pid:
                self.since = time.monotonic()
                self.hold(pid)
        elif not self.pid:
            self.left = True
        self.save()

    def closed(self):
        """The program that had it has ended."""
        short = time.monotonic() - self.since < SHORT
        self.release()
        self.left = short
        if not short:
            self.go(True)
        self.save()

    def show(self, colour):
        # LEDs are linear, a screen is not. "0 0 R G B 0": now but not saved in the BIOS, a steady light, no speed.
        rgb = [round(255 * c ** 2.2) for c in colour]
        os.pwrite(self.light, ('0 0 %d %d %d 0\n' % tuple(rgb)).encode(), 0)
        self.now = colour

    def go(self, smooth):
        if not self.want or self.pid or self.left:
            return
        if smooth and self.now != self.want:
            # What another program left cannot be read, so from there it comes up from dark.
            self.glide = (self.now or [0, 0, 0], time.monotonic())
        else:
            self.glide = None
            self.show(self.want)

    def step(self):
        start, began = self.glide
        t = min(1, (time.monotonic() - began) / GLIDE)
        eased = t * t * (3 - 2 * t)
        self.show(self.want if t == 1 else [a + (b - a) * eased for a, b in zip(start, self.want)])
        if t == 1:
            self.glide = None
            self.save()

    def told(self, line):
        if line == 'again':
            self.glide = None
            self.go(False)
        elif line == 'take':
            self.release()
            self.now = None
            self.go(True)
        else:
            colour, how = line.split()
            h, s, v = colorsys.rgb_to_hsv(*(int(colour[-6:][i:i + 2], 16) / 255 for i in (0, 2, 4)))
            # A pale colour is nearly white on LEDs, so it is made stronger. Greys stay white.
            want = list(colorsys.hsv_to_rgb(h, 0 if s < 0.08 else max(0.8, s), 1))
            if want != self.want:
                self.want, self.left = want, False
            elif self.glide:
                return
            self.go(how != 'rough')
        self.save()

    def run(self):
        rest = b''
        while True:
            for fd, _ in self.poll.poll(STEP * 1000 if self.glide else None):
                if fd == self.watch:
                    events, others = os.read(self.watch, 65536), False
                    while events:
                        size = 16 + struct.unpack_from('I', events, 12)[0]
                        others |= events[16:size].rstrip(b'\0') == os.path.basename(LIGHT).encode()
                        events = events[size:]
                    if others:
                        self.opened()
                elif fd == 0:
                    data = os.read(0, 4096)
                    if not data:
                        return  # Dux is gone
                    *lines, rest = (rest + data).split(b'\n')
                    for line in lines:
                        self.told(line.decode().strip())
                elif fd == self.pidfd:
                    self.closed()
            if self.glide:
                self.step()


if not os.path.exists(LIGHT):
    sys.exit('This computer has no keyboard of that kind')
if not os.access(LIGHT, os.W_OK):
    # Its package brings the udev rule for that, which works from the next start on.
    sys.exit('Not allowed to set the colour. Install OpenRGB, then restart the computer once')
Keyboard().run()
