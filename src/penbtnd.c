/*
 * penbtnd - map Novatek stylus side buttons to configurable actions.
 *
 * Watches the pen input node (default name NVTCapacitivePen) and runs the
 * action configured for single / double / long press of BTN_STYLUS (front)
 * and BTN_STYLUS2 (rear). Configuration is re-read whenever the file changes.
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <sys/inotify.h>
#include <time.h>
#include <unistd.h>

#define PARAM_MAX 256
#define ACT_MAX 16

struct action {
	char type[ACT_MAX];
	char param[PARAM_MAX];
};

struct btn {
	const char *name;
	unsigned short code;
	struct action single, dbl, lng;
	int down;
	long long down_ts;
	long long pending_ts; /* deadline of a pending single press, 0 = none */
};

static struct btn btns[2] = {
	{ .name = "front", .code = BTN_STYLUS },
	{ .name = "rear", .code = BTN_STYLUS2 },
};

static char device_name[64] = "NVTCapacitivePen";
static char config_path[256] = "/data/adb/pen-buttons/config.conf";
static int long_ms = 500;
static int double_ms = 300;
static int verbose = 0;

static long long now_ms(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (long long)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

static void logmsg(const char *fmt, ...)
{
	va_list ap;
	char ts[32];
	time_t t = time(NULL);
	struct tm tm;
	localtime_r(&t, &tm);
	strftime(ts, sizeof(ts), "%H:%M:%S", &tm);
	fprintf(stderr, "%s ", ts);
	va_start(ap, fmt);
	vfprintf(stderr, fmt, ap);
	va_end(ap);
	fputc('\n', stderr);
	fflush(stderr);
}

static void parse_action(const char *value, struct action *out)
{
	memset(out, 0, sizeof(*out));
	if (!value || !*value) {
		strcpy(out->type, "none");
		return;
	}
	const char *colon = strchr(value, ':');
	if (!colon) {
		strncpy(out->type, "none", ACT_MAX - 1);
		return;
	}
	size_t n = colon - value;
	if (n >= ACT_MAX)
		n = ACT_MAX - 1;
	memcpy(out->type, value, n);
	out->type[n] = 0;
	strncpy(out->param, colon + 1, PARAM_MAX - 1);
}

static void load_config(void)
{
	FILE *fp = fopen(config_path, "r");
	if (!fp) {
		logmsg("config not found: %s", config_path);
		return;
	}
	char line[512];
	while (fgets(line, sizeof(line), fp)) {
		char *p = line;
		while (*p == ' ' || *p == '\t')
			p++;
		if (*p == '#' || *p == '\n' || !*p)
			continue;
		char *eq = strchr(p, '=');
		if (!eq)
			continue;
		*eq = 0;
		char *key = p;
		char *val = eq + 1;
		char *nl = strpbrk(val, "\r\n");
		if (nl)
			*nl = 0;
		char *ke = key + strlen(key);
		while (ke > key && (ke[-1] == ' ' || ke[-1] == '\t'))
			*--ke = 0;

		if (!strcmp(key, "device_name")) {
			strncpy(device_name, val, sizeof(device_name) - 1);
		} else if (!strcmp(key, "long_ms")) {
			long_ms = atoi(val);
		} else if (!strcmp(key, "double_ms")) {
			double_ms = atoi(val);
		} else if (!strcmp(key, "front_single")) {
			parse_action(val, &btns[0].single);
		} else if (!strcmp(key, "front_double")) {
			parse_action(val, &btns[0].dbl);
		} else if (!strcmp(key, "front_long")) {
			parse_action(val, &btns[0].lng);
		} else if (!strcmp(key, "rear_single")) {
			parse_action(val, &btns[1].single);
		} else if (!strcmp(key, "rear_double")) {
			parse_action(val, &btns[1].dbl);
		} else if (!strcmp(key, "rear_long")) {
			parse_action(val, &btns[1].lng);
		}
	}
	fclose(fp);
	if (long_ms < 100)
		long_ms = 100;
	if (double_ms < 100)
		double_ms = 100;
	logmsg("config loaded: device=%s long=%dms double=%dms", device_name, long_ms, double_ms);
}

static void run_shell(const char *cmd)
{
	pid_t pid = fork();
	if (pid == 0) {
		setsid();
		int devnull = open("/dev/null", O_RDWR);
		if (devnull >= 0) {
			dup2(devnull, 0);
			dup2(devnull, 1);
			dup2(devnull, 2);
		}
		execl("/system/bin/sh", "sh", "-c", cmd, (char *)NULL);
		_exit(127);
	} else if (pid > 0) {
		if (verbose)
			logmsg("spawn pid=%d cmd=%s", (int)pid, cmd);
	}
}

static void fire(const struct btn *b, const char *gesture, const struct action *a)
{
	if (!strcmp(a->type, "none") || !a->type[0]) {
		if (verbose)
			logmsg("%s/%s -> none", b->name, gesture);
		return;
	}
	char cmd[512];
	if (!strcmp(a->type, "key")) {
		snprintf(cmd, sizeof(cmd), "/system/bin/input keyevent KEYCODE_%s", a->param);
	} else if (!strcmp(a->type, "app")) {
		snprintf(cmd, sizeof(cmd),
			 "/system/bin/monkey -p %s -c android.intent.category.LAUNCHER 1",
			 a->param);
	} else if (!strcmp(a->type, "shot")) {
		snprintf(cmd, sizeof(cmd),
			 "mkdir -p /sdcard/Pictures/Screenshots && /system/bin/screencap -p "
			 "/sdcard/Pictures/Screenshots/pen_$(date +%%Y%%m%%d_%%H%%M%%S).png");
	} else if (!strcmp(a->type, "cmd")) {
		snprintf(cmd, sizeof(cmd), "%s", a->param);
	} else {
		logmsg("unknown action type '%s'", a->type);
		return;
	}
	logmsg("%s/%s -> %s:%s", b->name, gesture, a->type, a->param);
	run_shell(cmd);
}

static int find_device(void)
{
	DIR *d = opendir("/dev/input");
	if (!d)
		return -1;
	struct dirent *de;
	char path[300];
	while ((de = readdir(d))) {
		if (strncmp(de->d_name, "event", 5) != 0)
			continue;
		snprintf(path, sizeof(path), "/dev/input/%s", de->d_name);
		int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
		if (fd < 0)
			continue;
		char name[80] = { 0 };
		if (ioctl(fd, EVIOCGNAME(sizeof(name) - 1), name) >= 0) {
			if (!strncmp(name, device_name, strlen(device_name))) {
				logmsg("using %s (%s)", path, name);
				closedir(d);
				return fd;
			}
		}
		close(fd);
	}
	closedir(d);
	return -1;
}

static void handle_event(struct input_event *ev)
{
	if (ev->type != EV_KEY)
		return;
	for (int i = 0; i < 2; i++) {
		struct btn *b = &btns[i];
		if (ev->code != b->code)
			continue;
		if (ev->value == 1) {
			b->down = 1;
			b->down_ts = now_ms();
		} else if (ev->value == 0 && b->down) {
			b->down = 0;
			long long dur = now_ms() - b->down_ts;
			if (dur >= long_ms) {
				b->pending_ts = 0;
				fire(b, "long", &b->lng);
			} else if (b->pending_ts) {
				b->pending_ts = 0;
				fire(b, "double", &b->dbl);
			} else {
				b->pending_ts = now_ms() + double_ms;
			}
		}
	}
}

/* Only EV_KEY matters; ABS sampling would wake us hundreds of times per second. */
static void mask_events(int fd)
{
	unsigned int types[] = { EV_ABS, EV_SYN, EV_MSC };
	for (unsigned i = 0; i < sizeof(types) / sizeof(types[0]); i++) {
		struct input_mask mask = { .type = types[i], .codes_size = 0, .codes_ptr = 0 };
		if (ioctl(fd, EVIOCSMASK, &mask) < 0 && verbose)
			logmsg("EVIOCSMASK type %u failed: %s", types[i], strerror(errno));
	}
}

static int open_device(void)
{
	int fd = find_device();
	if (fd >= 0)
		mask_events(fd);
	return fd;
}

int main(int argc, char **argv)
{
	for (int i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "--config") && i + 1 < argc)
			strncpy(config_path, argv[++i], sizeof(config_path) - 1);
		else if (!strcmp(argv[i], "--verbose"))
			verbose = 1;
		else if (!strcmp(argv[i], "--help")) {
			printf("usage: penbtnd [--config PATH] [--verbose]\n");
			return 0;
		}
	}
	signal(SIGPIPE, SIG_IGN);
	load_config();

	int ino = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
	if (ino >= 0)
		inotify_add_watch(ino, config_path, IN_MODIFY | IN_CLOSE_WRITE | IN_MOVED_TO);

	int fd = -1;
	while (fd < 0) {
		fd = open_device();
		if (fd < 0) {
			logmsg("pen device '%s' not found, retrying in 5s", device_name);
			sleep(5);
		}
	}

	for (;;) {
		long long now = now_ms();
		long long deadline = -1;
		for (int i = 0; i < 2; i++) {
			if (btns[i].pending_ts && (deadline < 0 || btns[i].pending_ts < deadline))
				deadline = btns[i].pending_ts;
		}
		int timeout = -1;
		if (deadline > 0) {
			long long d = deadline - now;
			timeout = d > 0 ? (int)d : 0;
		}

		struct pollfd pfds[2];
		int nfds = 1;
		pfds[0].fd = fd;
		pfds[0].events = POLLIN;
		pfds[0].revents = 0;
		if (ino >= 0) {
			pfds[1].fd = ino;
			pfds[1].events = POLLIN;
			pfds[1].revents = 0;
			nfds = 2;
		}
		int r = poll(pfds, nfds, timeout);
		if (r < 0 && errno != EINTR) {
			logmsg("poll failed: %s", strerror(errno));
			break;
		}
		if (r > 0 && (pfds[0].revents & POLLIN)) {
			struct input_event evs[64];
			ssize_t n;
			while ((n = read(fd, evs, sizeof(evs))) > 0) {
				int cnt = (int)(n / sizeof(struct input_event));
				for (int k = 0; k < cnt; k++)
					handle_event(&evs[k]);
				if (cnt < (int)(sizeof(evs) / sizeof(evs[0])))
					break;
			}
			if (n < 0 && errno != EAGAIN) {
				logmsg("read error, reopening device");
				close(fd);
				fd = -1;
				while (fd < 0) {
					fd = open_device();
					if (fd < 0)
						sleep(5);
				}
			}
		}

		long long now2 = now_ms();
		for (int i = 0; i < 2; i++) {
			if (btns[i].pending_ts && now2 >= btns[i].pending_ts) {
				btns[i].pending_ts = 0;
				fire(&btns[i], "single", &btns[i].single);
			}
		}

		if (r > 0 && nfds > 1 && (pfds[1].revents & POLLIN)) {
			char buf[1024];
			while (read(ino, buf, sizeof(buf)) > 0)
				;
			logmsg("config changed, reloading");
			load_config();
			inotify_add_watch(ino, config_path, IN_MODIFY | IN_CLOSE_WRITE | IN_MOVED_TO);
		}
	}
	close(fd);
	return 0;
}
