"""The keyboard of ASUS TUF laptops, which has one colour. lights.py lights it without OpenRGB, for as long as no other
program wants it.

Another program that opens the light gets it at once. When it closes, the theme's colour comes back. What a short command
set stays until the theme's colour changes. In between this sleeps: the kernel wakes it, nothing is polled.
"""
import ctypes, json, os, struct, sys, time

LIGHT = os.path.realpath('/sys/class/leds/asus::kbd_backlight/kbd_rgb_mode')
STATE = (os.environ.get('XDG_RUNTIME_DIR') or '/tmp') + '/rgbLights.json'  # outlives a restart of Dux, not a logout
GLIDE = 0.8  # seconds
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
            if comm(pid).lower().startswith(KNOWN) and b'--server' not in arguments(pid):  # that one only does what it is told
                return pid
        except OSError:
            pass


def arguments(pid):
    with open(f'/proc/{pid}/cmdline', 'rb') as f:
        return f.read().split(b'\0')


def newer_me(pid):
    """Whether it is this program, started again."""
    try:
        return os.path.abspath(sys.argv[0]).encode() in arguments(pid)
    except OSError:
        return False


class Keyboard:
    id = 'ASUS TUF Laptop Keyboard'

    def __init__(self, changed):
        self.changed = changed  # called when somebody else has it
        # Kept open, so whoever else opens it is not us. Its folder is watched, as nobody may read the file itself.
        self.light = os.open(LIGHT, os.O_WRONLY | os.O_CLOEXEC)
        libc = ctypes.CDLL(None, use_errno=True)
        self.watch = libc.inotify_init1(os.O_CLOEXEC | os.O_NONBLOCK)
        if self.watch < 0 or libc.inotify_add_watch(self.watch, os.path.dirname(LIGHT).encode(), IN_OPEN) < 0:
            raise OSError('cannot watch the light: ' + os.strerror(ctypes.get_errno()))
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
            self.changed()

    def hold(self, pid):
        self.release()
        try:
            self.pidfd = os.pidfd_open(pid)
        except OSError:
            self.left = True
            return
        self.pid, self.left = pid, False

    def release(self):
        if self.pidfd is not None:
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

    def set(self, colour, smooth):
        """The theme's colour, or None to leave the keyboard alone"""
        if colour != self.want:
            self.want, self.left = colour, False
            if colour:
                self.go(smooth)
            else:
                self.glide = self.now = None
        elif not self.glide:
            self.go(smooth)
        self.save()

    def again(self):
        """After sleep, when the keyboard may have forgotten its colour"""
        self.glide = None
        self.go(False)
        self.save()

    def take(self):
        """Takes it back from whoever has it."""
        self.release()
        self.now = None
        self.go(True)
        self.save()

    def files(self):
        return [self.watch] + ([self.pidfd] if self.pidfd is not None else [])

    def ready(self, files):
        if self.pidfd in files:
            self.closed()
        if self.watch in files:
            events, others = os.read(self.watch, 65536), False
            while events:
                size = 16 + struct.unpack_from('I', events, 12)[0]
                others |= events[16:size].rstrip(b'\0') == os.path.basename(LIGHT).encode()
                events = events[size:]
            if others:
                self.opened()
