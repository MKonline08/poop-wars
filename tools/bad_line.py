"""A bad line between two games on this PC: python bad_line.py <port here> <port of the host> <ms there and back> <percent lost>
Everything that comes in on 127.0.0.1 is passed on later, or not at all. Only for tests."""
import heapq, random, select, socket, sys, time

here, there, lag, loss = int(sys.argv[1]), int(sys.argv[2]), float(sys.argv[3]) / 2000.0, float(sys.argv[4]) / 100.0
front = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
front.bind(("127.0.0.1", here))
back = {}   # client -> socket to the host
owner = {}  # socket -> client
later = []  # (when, number, socket, to, data)
n = lost = 0
if hasattr(socket, "SIO_UDP_CONNRESET"):
    front.ioctl(socket.SIO_UDP_CONNRESET, False)
told = time.time()
while True:
    wait = max(0.0, min(0.5, later[0][0] - time.time())) if later else 0.5
    ready, _, _ = select.select([front] + list(owner), [], [], wait)
    for s in ready:
        for _ in range(200):
            try:
                s.setblocking(False)
                data, who = s.recvfrom(65536)
            except OSError:
                break
            n += 1
            if random.random() < loss:
                lost += 1
                continue
            when = time.time() + lag * random.uniform(0.85, 1.25)
            if s is front:
                if who not in back:
                    back[who] = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    back[who].bind(("127.0.0.1", 0))
                    owner[back[who]] = who
                heapq.heappush(later, (when, n, back[who], ("127.0.0.1", there), data))
            else:
                heapq.heappush(later, (when, n, front, owner[s], data))
    while later and later[0][0] <= time.time():
        _, _, s, to, data = heapq.heappop(later)
        try:
            s.sendto(data, to)
        except OSError:
            pass
    if time.time() - told > 10:
        told = time.time()
        print("packets", n, "lost", lost, flush=True)
