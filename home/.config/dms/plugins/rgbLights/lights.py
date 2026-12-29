#!/usr/bin/env python3
"""Every light that OpenRGB knows, and the keyboard of ASUS TUF laptops without it, in the theme's colours.
Addon.qml keeps this running.

Reads lines:  {"colours": ["#rrggbb", ...], ...}   what is wanted, see WANT
              again                                after sleep, when lights may have forgotten their colour
              take                                 takes them back from whoever changed them
Prints a line of JSON when something changes: {"state": "...", "lights": [{"id", "works", "note"}, ...]}

It talks to OpenRGB's server, and starts one if there is none. The lights are set when the theme changes, and in between
this sleeps, so what you set in OpenRGB or a game stays until then. Nothing is saved in the lights themselves, except in
those that can only be set that way.
"""
import colorsys, json, os, select, shutil, socket, struct, subprocess, sys, time

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keyboard

WANT = {'colours': [], 'spread': False, 'smooth': True, 'brightness': 100,
        'off': [],      # ids of lights to leave alone
        'server': '',   # host or host:port; empty is this computer
        'start': True}  # start a server here if there is none
PORT, PROTOCOL = 6742, 3
UNIT = 'dux-openrgb.service'
GLIDE, STEP = 0.8, 0.04  # seconds
COUNT, DATA, VERSION, NAME, CHANGED, LEDS, MODE = 0, 1, 40, 50, 100, 1050, 1101
PER_LED, OWN_COLOUR, SAVES = 1 << 5, 1 << 6, 1 << 9  # what a mode can do
STEADY = ('direct', 'custom', 'static', 'solid', 'steady', 'on')  # modes that do not move, the best first


class Reader:
    def __init__(self, data):
        self.data, self.at = data, 0

    def take(self, form):
        values = struct.unpack_from('<' + form, self.data, self.at)
        self.at += struct.calcsize('<' + form)
        return values if len(values) > 1 else values[0]

    def text(self):
        size = self.take('H')
        self.at += size
        return self.data[self.at - size:self.at].rstrip(b'\0').decode(errors='replace')


class Light:
    def __init__(self, number, data):
        r = Reader(data)
        r.take('Ii')  # size, type
        self.number, self.name = number, r.text()
        *_, self.location = [r.text() for _ in range(5)]  # vendor, description, version, serial, location
        count, _ = r.take('Hi')
        modes = [self.read_mode(r, i) for i in range(count)]
        # Where each LED is in its zone, from 0 to 1, so that a fan and a strip each show all colours.
        self.places = []
        for _ in range(r.take('H')):
            r.text()
            _, _, _, leds, size = r.take('iIIIH')
            places = [i / max(1, leds - 1) for i in range(leds)]
            if size:  # a keyboard: from left to right
                height, width = r.take('II')
                for i, led in enumerate(r.take(f'{height * width}I') if height * width > 1 else [r.take('I')]):
                    if led < leds:
                        places[led] = i % width / max(1, width - 1)
            self.places += places
        self.places = self.places[:r.take('H')]
        self.mode = min(filter(None, modes), key=lambda m: m['rank'], default=None)
        if self.mode and self.mode['per_led'] and not self.places:
            self.mode = None  # a header on the motherboard that nobody told how many LEDs it has
        self.now = None

    @staticmethod
    def read_mode(r, index):
        start = r.at
        name = r.text().lower()
        head = r.at - start
        fields = list(r.take('12I'))
        flags, least = fields[1], fields[6]
        colours = r.take('H')
        r.at += 4 * colours
        if name not in STEADY or not flags & (PER_LED | OWN_COLOUR):
            return None
        per_led = bool(flags & PER_LED)
        fields[11] = 1 if per_led else 2
        return {'index': index, 'per_led': per_led, 'saves': bool(flags & SAVES), 'colours': max(1, least, colours),
                'rank': (bool(flags & SAVES), not per_led, STEADY.index(name)),
                'head': r.data[start:start + head] + struct.pack('<12I', *fields)}

    def wanted(self, colours):
        if not self.mode['per_led']:
            return [colours[0]] * self.mode['colours']
        return [blend(colours, place) for place in self.places]


def blend(colours, place):
    at = place * (len(colours) - 1)
    i = min(int(at), max(0, len(colours) - 2))
    return mix(colours[i], colours[min(i + 1, len(colours) - 1)], at - i)


def mix(a, b, t):
    return [x + (y - x) * t for x, y in zip(a, b)]


def strong(colour):
    h, s, v = colorsys.rgb_to_hsv(*(int(colour[-6:][i:i + 2], 16) / 255 for i in (0, 2, 4)))
    # A pale colour is nearly white on LEDs, so it is made stronger. Greys stay white.
    return colorsys.hsv_to_rgb(h, 0 if s < 0.08 else max(0.8, s), 1)


def pack(colours):
    return struct.pack('<H', len(colours)) + b''.join(bytes([*(round(255 * c) for c in colour), 0]) for colour in colours)


def sized(data):
    return struct.pack('<I', len(data) + 4) + data


class Lights:
    def __init__(self):
        self.want, self.told = dict(WANT), False
        self.sock = self.glide = self.said = None
        self.lights, self.found, self.buffer = [], {}, b''
        self.count, self.state = None, 'starting'
        self.next, self.tries, self.started = 0, 0, False  # next: when to look for a server, None for not at all
        self.keyboard = self.trouble = None
        if os.path.exists(keyboard.LIGHT):
            try:
                self.keyboard = keyboard.Keyboard(self.say)
            except PermissionError:
                # Its package brings the udev rule for that, which works from the next start on.
                self.trouble = 'Not allowed to set the colour. Install OpenRGB, then restart the computer once'
            except OSError as e:
                self.trouble = str(e)

    def say(self, state=None):
        self.state = state or self.state
        lights = [{'id': l.id, 'works': bool(l.mode), 'note': '' if l.mode else
                   'Has no steady colour, or OpenRGB does not know yet how many LEDs it has'} for l in self.lights]
        if self.keyboard:
            has = self.keyboard.said
            note = {None: '', 'theme': '', 'left': 'Another program set its colour, until the theme changes'}.get(has, f'{has} has it now')
            lights.insert(0, {'id': self.keyboard.id, 'works': True, 'note': note})
        elif self.trouble:
            lights.insert(0, {'id': keyboard.Keyboard.id, 'works': False, 'note': self.trouble})
        said = json.dumps({'state': self.state, 'lights': lights})
        if said != self.said:
            self.said = said
            print(said, flush=True)

    # === The server ===
    def connect(self):
        host, _, port = self.want['server'].strip().partition(':')
        try:
            self.sock = socket.create_connection((host or '127.0.0.1', int(port or PORT)), 3)
        except (OSError, ValueError):
            self.tries += 1
            self.next = time.monotonic() + (2 if self.tries < 30 else 60)
            self.say(self.start() if not host else 'no server at ' + self.want['server'])
            return
        self.sock.settimeout(5)
        self.buffer, self.tries = b'', 0
        self.send(VERSION, struct.pack('<I', PROTOCOL))
        self.send(NAME, b'Dux\0')

    def start(self):
        if self.started:
            return 'starting' if self.tries < 30 else 'OpenRGB does not start'
        if not self.want['start']:
            return 'no server'
        if not shutil.which('openrgb'):
            self.next = None
            return 'OpenRGB is not installed'
        if subprocess.run(['pgrep', '-ix', 'openrgb'], stdout=subprocess.DEVNULL).returncode == 0:
            return 'OpenRGB is open without its server'  # two of them would get in each other's way
        # Not a child of Dux: finding the lights takes a while, so it outlives a restart of Dux. Only this computer may connect.
        subprocess.run(['systemd-run', '--user', '--quiet', '--collect', '--unit', UNIT, '--description', 'RGB lights for Dux',
                        'openrgb', '--server', '--server-host', '127.0.0.1', '--server-port', str(PORT), '--noautoconnect'])
        self.started, self.tries = True, 0
        return 'starting'

    def drop(self):
        if self.sock:
            self.sock.close()
        self.sock = self.glide = self.count = None
        self.lights, self.started = [], False
        self.next = time.monotonic() + 2

    def send(self, what, data=b'', light=0):
        self.sock.sendall(struct.pack('<4sIII', b'ORGB', light, what, len(data)) + data)

    def receive(self):
        data = self.sock.recv(65536)
        if not data:
            raise OSError('closed')
        self.buffer += data
        while len(self.buffer) >= 16:
            magic, light, what, size = struct.unpack_from('<4sIII', self.buffer)
            if magic != b'ORGB':
                raise OSError('not OpenRGB')
            if len(self.buffer) < 16 + size:
                break
            data, self.buffer = self.buffer[16:16 + size], self.buffer[16 + size:]
            self.got(what, light, data)

    def got(self, what, number, data):
        if what == VERSION:
            if struct.unpack('<I', data)[0] < PROTOCOL:
                sys.exit('OpenRGB is too old: this needs 0.8 or later')
            self.send(COUNT)
        elif what == CHANGED:
            self.send(COUNT)
        elif what == COUNT:
            self.count, self.found = struct.unpack_from('<I', data)[0], {}
            for i in range(self.count):
                self.send(DATA, struct.pack('<I', PROTOCOL), i)
            self.complete()
        elif what == DATA and self.count is not None:
            try:
                self.found[number] = Light(number, data)
            except (struct.error, IndexError) as e:
                print(f'light {number} cannot be read: {e}', file=sys.stderr, flush=True)
                self.found[number] = None
            self.complete()

    def complete(self):
        if len(self.found) < self.count:
            return
        self.count = None
        # The keyboard is not needed twice.
        self.lights = [l for _, l in sorted(self.found.items()) if l and not l.location.endswith('asus::kbd_backlight')]
        seen = {}
        for light in self.lights:  # four memory modules have one name
            seen[light.name] = n = seen.get(light.name, 0) + 1
            light.id = light.name if n == 1 else f'{light.name} {n}'
        self.say('ready')
        self.go(False)

    # === The colours ===
    def colours(self, gamma=2.2):
        # Brightness as the eye sees it. Only that is corrected for LEDs: done to each of red, green and blue, pink turns red.
        light = (self.want['brightness'] / 100) ** gamma
        return [[c * light for c in strong(colour)] for colour in self.want['colours']]

    def set_keyboard(self):
        """The keyboard to its wanted colour"""
        if self.keyboard and self.want['colours']:
            self.keyboard.set(None if self.keyboard.id in self.want['off'] else self.colours(1)[0], self.want['smooth'])  # it corrects by itself

    def go(self, smooth):
        """The lights of OpenRGB to the wanted colours. Those that glide take a while, the others change at once."""
        self.glide = None
        if not self.sock or not self.want['colours']:
            return
        colours = self.colours() if self.want['spread'] else self.colours()[:1]
        gliding = []
        for light in self.lights:
            if not light.mode or light.id in self.want['off']:
                light.now = None
                continue
            to, start = light.wanted(colours), light.now
            if smooth and start == to:
                continue
            glides = smooth and start and light.mode['per_led'] and not light.mode['saves']
            self.show(light, start if glides else to, True)
            if glides:
                gliding.append((light, start, to))
        if gliding:
            self.glide = gliding, time.monotonic()

    def show(self, light, colours, mode=False):
        own = [] if light.mode['per_led'] else colours
        if mode:
            self.send(MODE, sized(struct.pack('<i', light.mode['index']) + light.mode['head'] + pack(own)), light.number)
        if light.mode['per_led']:
            self.send(LEDS, sized(pack(colours)), light.number)
        light.now = colours

    def step(self):
        gliding, began = self.glide
        t = min(1, (time.monotonic() - began) / GLIDE)
        eased = t * t * (3 - 2 * t)
        for light, start, to in gliding:
            self.show(light, to if t == 1 else [mix(a, b, eased) for a, b in zip(start, to)])
        if t == 1:
            self.glide = None

    def hear(self, line):
        if line in ('again', 'take'):
            if self.keyboard:
                getattr(self.keyboard, line)()
            self.go(False)
            return
        old, self.want = self.want, WANT | json.loads(line)
        self.set_keyboard()
        if not self.told or old['server'] != self.want['server'] or old['start'] != self.want['start']:
            if not self.want['start'] or self.want['server']:  # ours is not needed any more
                subprocess.run(['systemctl', '--user', '--quiet', 'stop', UNIT], stderr=subprocess.DEVNULL)
            self.drop()
            self.told, self.next, self.tries = True, 0, 0
        elif old != self.want:
            self.go(self.want['smooth'])

    def wait(self):
        """How long nothing has to be done, or None"""
        if self.glide or self.keyboard and self.keyboard.glide:
            return STEP
        if self.sock or not self.told or self.next is None:
            return None
        return max(0, self.next - time.monotonic())

    def run(self):
        rest = b''
        while True:
            if self.told and not self.sock and self.next is not None and time.monotonic() >= self.next:
                try:
                    self.connect()
                except OSError:
                    self.drop()
            files = [0] + ([self.sock] if self.sock else []) + (self.keyboard.files() if self.keyboard else [])
            ready, _, _ = select.select(files, [], [], self.wait())
            if self.keyboard:
                self.keyboard.ready(ready)
                if self.keyboard.glide:
                    self.keyboard.step()
            lines = []
            if 0 in ready:
                data = os.read(0, 65536)
                if not data:
                    return  # Dux is gone
                *lines, rest = (rest + data).split(b'\n')
            try:
                if self.sock and self.sock in ready:
                    self.receive()
                for line in lines:
                    self.hear(line.decode().strip())
                if self.glide:
                    self.step()
            except OSError:
                self.drop()
                self.say('no server')


if __name__ == '__main__':
    Lights().run()
