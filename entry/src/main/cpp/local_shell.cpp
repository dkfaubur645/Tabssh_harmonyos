#include "local_shell.h"

#include <atomic>
#include <algorithm>
#include <chrono>
#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <dirent.h>
#include <fcntl.h>
#include <fstream>
#include <ifaddrs.h>
#include <mutex>
#include <netdb.h>
#include <netinet/icmp6.h>
#include <netinet/ip_icmp.h>
#include <arpa/inet.h>
#include <poll.h>
#include <sstream>
#include <string>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <unordered_map>
#include <vector>

namespace opentabssh {
namespace {
struct LocalProcess {
    int readFd;
    int writeFd;
    pid_t pid;
    bool pty;
    bool builtin;
    std::string cwd;
    std::string input;
    std::string output;
    std::string sshSession;
    std::string sshChannel;
    std::string sshHost;
    std::string sshUser;
    std::string sshPassword;
    std::string sshFingerprint;
    int32_t sshPort = 22;
    int32_t sshStage = 0; // 0=command, 1=password, 2=host-key confirmation.
};
std::mutex g_mutex;
std::unordered_map<std::string, LocalProcess> g_processes;
std::atomic<uint64_t> g_sequence {1};

NativeResult Error(const std::string& message) { return {false, errno, message, ""}; }
NativeResult Success(const std::string& data = "") { return {true, 0, "ok", data}; }

std::string JoinPath(const std::string& cwd, const std::string& path)
{
    if (path.empty()) return cwd;
    if (path.front() == '/') return path;
    return cwd + (cwd.back() == '/' ? "" : "/") + path;
}

std::vector<std::string> ParseWords(const std::string& command)
{
    std::vector<std::string> words;
    std::string current;
    char quote = 0;
    bool escaped = false;
    for (char ch : command) {
        if (escaped) { current.push_back(ch); escaped = false; continue; }
        if (ch == '\\' && quote != '\'') { escaped = true; continue; }
        if (quote != 0) {
            if (ch == quote) quote = 0; else current.push_back(ch);
        } else if (ch == '\'' || ch == '"') {
            quote = ch;
        } else if (ch == ' ' || ch == '\t') {
            if (!current.empty()) { words.push_back(current); current.clear(); }
        } else {
            current.push_back(ch);
        }
    }
    if (escaped) current.push_back('\\');
    if (!current.empty()) words.push_back(current);
    return words;
}

std::string FileMode(mode_t mode)
{
    std::string result = S_ISDIR(mode) ? "d" : S_ISLNK(mode) ? "l" : "-";
    const mode_t bits[] = {S_IRUSR, S_IWUSR, S_IXUSR, S_IRGRP, S_IWGRP, S_IXGRP, S_IROTH, S_IWOTH, S_IXOTH};
    const char names[] = {'r','w','x','r','w','x','r','w','x'};
    for (size_t index = 0; index < 9; ++index) result.push_back((mode & bits[index]) ? names[index] : '-');
    return result;
}

std::string ReadFile(const std::string& path)
{
    std::ifstream stream(path, std::ios::binary);
    if (!stream) return "";
    std::ostringstream output;
    output << stream.rdbuf();
    return output.str();
}

bool CopyFile(const std::string& source, const std::string& target)
{
    std::ifstream input(source, std::ios::binary);
    std::ofstream output(target, std::ios::binary | std::ios::trunc);
    if (!input || !output) return false;
    output << input.rdbuf();
    return !input.bad() && output.good();
}

std::string BuiltinPrompt(const LocalProcess& process) { return "tabssh:" + process.cwd + "$ "; }

std::string EscapeJsonText(const std::string& value)
{
    std::string result;
    for (char ch : value) {
        if (ch == '\\' || ch == '"') { result.push_back('\\'); result.push_back(ch); }
        else if (ch == '\n') result += "\\n";
        else if (ch == '\r') result += "\\r";
        else result.push_back(ch);
    }
    return result;
}

std::string JsonField(const std::string& json, const std::string& key)
{
    const std::string marker = "\"" + key + "\":\"";
    size_t start = json.find(marker);
    if (start == std::string::npos) return "";
    start += marker.size();
    size_t end = json.find('"', start);
    return end == std::string::npos ? "" : json.substr(start, end - start);
}

void ClearSsh(LocalProcess& process)
{
    if (!process.sshChannel.empty()) CloseChannel(process.sshChannel);
    if (!process.sshSession.empty()) Disconnect(process.sshSession);
    std::fill(process.sshPassword.begin(), process.sshPassword.end(), '\0');
    process.sshChannel.clear(); process.sshSession.clear(); process.sshPassword.clear();
    process.sshFingerprint.clear(); process.sshStage = 0;
}

std::string CompleteSshConnect(LocalProcess& process, bool confirmHostKey)
{
    if (confirmHostKey) {
        NativeResult trust = ConfirmHostKey(process.sshSession, process.sshFingerprint);
        if (!trust.ok) { std::string error = "ssh: " + trust.message + "\r\n"; ClearSsh(process); return error + BuiltinPrompt(process); }
    }
    NativeResult connected = Connect(process.sshSession);
    if (!connected.ok && (connected.code == 1001 || connected.code == 1002)) {
        process.sshFingerprint = JsonField(connected.data, "fingerprint");
        process.sshStage = 2;
        return "The authenticity of host '" + process.sshHost + "' cannot be established.\r\n" +
            JsonField(connected.data, "algorithm") + " key fingerprint is " + process.sshFingerprint +
            ".\r\nContinue connecting (yes/no)? ";
    }
    if (!connected.ok) { std::string error = "ssh: " + connected.message + "\r\n"; ClearSsh(process); return error + BuiltinPrompt(process); }
    process.sshChannel = OpenShell(process.sshSession);
    std::fill(process.sshPassword.begin(), process.sshPassword.end(), '\0'); process.sshPassword.clear();
    process.sshStage = 0;
    if (process.sshChannel.empty()) { std::string error = "ssh: failed to open remote PTY\r\n"; ClearSsh(process); return error + BuiltinPrompt(process); }
    return "Connected to " + process.sshUser + "@" + process.sshHost + ". Escape with Ctrl+].\r\n";
}

std::string BeginSsh(LocalProcess& process, const std::vector<std::string>& args)
{
    int32_t port = 22;
    std::string destination;
    for (size_t index = 1; index < args.size(); ++index) {
        if (args[index] == "-p" && index + 1 < args.size()) { port = std::atoi(args[++index].c_str()); }
        else if (!args[index].empty() && args[index][0] != '-') destination = args[index];
    }
    size_t separator = destination.find('@');
    if (separator == std::string::npos || separator == 0 || separator + 1 >= destination.size() || port < 1 || port > 65535) {
        return "usage: ssh [-p port] user@host\r\n" + BuiltinPrompt(process);
    }
    process.sshUser = destination.substr(0, separator);
    process.sshHost = destination.substr(separator + 1);
    process.sshPort = port;
    process.sshStage = 1;
    return process.sshUser + "@" + process.sshHost + "'s password: ";
}

uint16_t InternetChecksum(const void* data, size_t length)
{
    const uint16_t* words = static_cast<const uint16_t*>(data); uint32_t sum = 0;
    while (length > 1) { sum += *words++; length -= 2; }
    if (length == 1) sum += *reinterpret_cast<const uint8_t*>(words);
    while (sum >> 16) sum = (sum & 0xffffU) + (sum >> 16);
    return static_cast<uint16_t>(~sum);
}

std::string PingHost(const std::string& host, int count)
{
    addrinfo hints {}; hints.ai_family = AF_UNSPEC; hints.ai_socktype = SOCK_DGRAM;
    addrinfo* addresses = nullptr; int resolved = getaddrinfo(host.c_str(), nullptr, &hints, &addresses);
    if (resolved != 0 || addresses == nullptr) return "ping: " + host + ": name resolution failed\r\n";
    addrinfo* address = addresses;
    int protocol = address->ai_family == AF_INET6 ? IPPROTO_ICMPV6 : IPPROTO_ICMP;
    int fd = socket(address->ai_family, SOCK_DGRAM, protocol);
    if (fd < 0) fd = socket(address->ai_family, SOCK_RAW, protocol);
    if (fd < 0) { freeaddrinfo(addresses); return "ping: ICMP socket denied by the application sandbox\r\n"; }
    char numeric[NI_MAXHOST] {};
    getnameinfo(address->ai_addr, address->ai_addrlen, numeric, sizeof(numeric), nullptr, 0, NI_NUMERICHOST);
    std::ostringstream out; out << "PING " << host << " (" << numeric << ")\r\n";
    int received = 0;
    for (int sequence = 1; sequence <= count; ++sequence) {
        unsigned char packet[64] {};
        if (address->ai_family == AF_INET6) {
            icmp6_hdr* header = reinterpret_cast<icmp6_hdr*>(packet); header->icmp6_type = ICMP6_ECHO_REQUEST;
            header->icmp6_id = htons(static_cast<uint16_t>(getpid())); header->icmp6_seq = htons(static_cast<uint16_t>(sequence));
        } else {
            icmphdr* header = reinterpret_cast<icmphdr*>(packet); header->type = ICMP_ECHO;
            header->un.echo.id = htons(static_cast<uint16_t>(getpid())); header->un.echo.sequence = htons(static_cast<uint16_t>(sequence));
            header->checksum = InternetChecksum(packet, sizeof(packet));
        }
        auto started = std::chrono::steady_clock::now();
        ssize_t sent = sendto(fd, packet, sizeof(packet), 0, address->ai_addr, address->ai_addrlen);
        pollfd wait {fd, POLLIN, 0}; int ready = sent > 0 ? poll(&wait, 1, 1200) : -1;
        unsigned char response[512] {}; sockaddr_storage source {}; socklen_t sourceLength = sizeof(source);
        ssize_t bytes = ready > 0 ? recvfrom(fd, response, sizeof(response), 0, reinterpret_cast<sockaddr*>(&source), &sourceLength) : -1;
        if (bytes > 0) {
            ++received; double elapsed = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - started).count();
            out << bytes << " bytes from " << numeric << ": icmp_seq=" << sequence << " time=" << elapsed << " ms\r\n";
        } else out << "Request timeout for icmp_seq " << sequence << "\r\n";
    }
    close(fd); freeaddrinfo(addresses);
    out << "--- " << host << " ping statistics ---\r\n" << count << " packets transmitted, " << received << " received\r\n";
    return out.str();
}

std::string ResolveHost(const std::string& host)
{
    addrinfo hints {}; hints.ai_family = AF_UNSPEC; addrinfo* addresses = nullptr;
    if (getaddrinfo(host.c_str(), nullptr, &hints, &addresses) != 0) return "nslookup: resolution failed\r\n";
    std::ostringstream out;
    for (addrinfo* item = addresses; item != nullptr; item = item->ai_next) {
        char value[NI_MAXHOST] {};
        if (getnameinfo(item->ai_addr, item->ai_addrlen, value, sizeof(value), nullptr, 0, NI_NUMERICHOST) == 0) out << value << "\r\n";
    }
    freeaddrinfo(addresses); return out.str();
}

std::string NetworkAddresses()
{
    ifaddrs* list = nullptr; if (getifaddrs(&list) != 0) return "ip: network interfaces unavailable\r\n";
    std::ostringstream out;
    for (ifaddrs* item = list; item != nullptr; item = item->ifa_next) {
        if (item->ifa_addr == nullptr || (item->ifa_addr->sa_family != AF_INET && item->ifa_addr->sa_family != AF_INET6)) continue;
        char value[NI_MAXHOST] {}; socklen_t length = item->ifa_addr->sa_family == AF_INET ? sizeof(sockaddr_in) : sizeof(sockaddr_in6);
        if (getnameinfo(item->ifa_addr, length, value, sizeof(value), nullptr, 0, NI_NUMERICHOST) == 0) out << item->ifa_name << "  " << value << "\r\n";
    }
    freeifaddrs(list); return out.str();
}

std::string RunBuiltin(LocalProcess& process, const std::string& command)
{
    std::vector<std::string> args = ParseWords(command);
    if (args.empty()) return BuiltinPrompt(process);
    const std::string& name = args[0];
    std::ostringstream out;
    if (name == "help") {
        out << "Sandbox commands: help appinfo pwd cd ls cat echo clear env whoami id uname date "
               "mkdir touch rm rmdir cp mv stat head tail wc grep ping nslookup ip ssh\r\n";
        out << "Access is limited to paths visible to the HarmonyOS application sandbox.\r\n";
    } else if (name == "appinfo") {
        utsname systemInfo {};
        out << "Application: OpenTabSSH\r\n"
            << "Bundle: com.open.tabssh\r\n"
            << "Process: pid=" << getpid() << " uid=" << getuid() << " gid=" << getgid() << "\r\n"
            << "Sandbox: " << process.cwd << "\r\n";
        if (uname(&systemInfo) == 0) {
            out << "System: " << systemInfo.sysname << " " << systemInfo.release << " " << systemInfo.machine << "\r\n";
        }
        out << "Network interfaces:\r\n" << NetworkAddresses()
            << "Capabilities: filesystem app-sandbox, DNS, ICMP ping, IPv4/IPv6, SSH client\r\n";
    } else if (name == "pwd") {
        out << process.cwd << "\r\n";
    } else if (name == "cd") {
        std::string target = JoinPath(process.cwd, args.size() > 1 ? args[1] : process.cwd);
        char resolved[PATH_MAX] {};
        struct stat info {};
        if (realpath(target.c_str(), resolved) != nullptr && stat(resolved, &info) == 0 && S_ISDIR(info.st_mode)) {
            process.cwd = resolved;
        } else out << "cd: " << target << ": " << strerror(errno) << "\r\n";
    } else if (name == "ls") {
        bool longMode = args.size() > 1 && args[1] == "-l";
        std::string target = JoinPath(process.cwd, args.size() > (longMode ? 2U : 1U) ? args[longMode ? 2 : 1] : ".");
        DIR* directory = opendir(target.c_str());
        if (directory == nullptr) out << "ls: " << target << ": " << strerror(errno) << "\r\n";
        else {
            std::vector<std::string> names;
            while (dirent* entry = readdir(directory)) if (std::string(entry->d_name) != ".") names.emplace_back(entry->d_name);
            closedir(directory);
            std::sort(names.begin(), names.end());
            for (const std::string& item : names) {
                if (longMode) {
                    struct stat info {};
                    std::string path = JoinPath(target, item);
                    if (lstat(path.c_str(), &info) == 0) out << FileMode(info.st_mode) << " " << info.st_size << " ";
                }
                out << item << (longMode ? "\r\n" : "  ");
            }
            if (!longMode) out << "\r\n";
        }
    } else if (name == "cat" || name == "head" || name == "tail") {
        if (args.size() < 2) out << name << ": missing file\r\n";
        else {
            std::string path = JoinPath(process.cwd, args[1]);
            std::ifstream probe(path, std::ios::binary);
            if (!probe) { out << name << ": " << path << ": " << strerror(errno) << "\r\n"; out << BuiltinPrompt(process); return out.str(); }
            probe.close();
            std::string data = ReadFile(path);
            if (name == "cat") out << data;
            else {
                std::vector<std::string> lines; std::istringstream input(data); std::string line;
                while (std::getline(input, line)) lines.push_back(line);
                size_t start = name == "tail" && lines.size() > 10 ? lines.size() - 10 : 0;
                size_t end = name == "head" ? std::min<size_t>(10, lines.size()) : lines.size();
                for (size_t i = start; i < end; ++i) out << lines[i] << "\r\n";
            }
            if (!data.empty() && data.back() != '\n') out << "\r\n";
        }
    } else if (name == "echo") {
        for (size_t i = 1; i < args.size(); ++i) out << (i == 1 ? "" : " ") << args[i];
        out << "\r\n";
    } else if (name == "clear") {
        out << "\x1b[2J\x1b[H";
    } else if (name == "env") {
        out << "HOME=" << process.cwd << "\r\nPWD=" << process.cwd
            << "\r\nTMPDIR=/data/storage/el2/base/cache\r\nTERM=xterm-256color\r\n";
    } else if (name == "whoami") {
        out << "app-sandbox\r\n";
    } else if (name == "id") {
        out << "uid=" << getuid() << " gid=" << getgid() << " (application sandbox)\r\n";
    } else if (name == "uname") {
        utsname value {};
        if (uname(&value) == 0) out << value.sysname << " " << value.nodename << " " << value.release << " " << value.machine << "\r\n";
    } else if (name == "date") {
        std::time_t now = std::time(nullptr); char value[64] {};
        std::strftime(value, sizeof(value), "%Y-%m-%d %H:%M:%S %z", std::localtime(&now)); out << value << "\r\n";
    } else if (name == "mkdir" || name == "touch" || name == "rm" || name == "rmdir") {
        if (args.size() < 2) out << name << ": missing path\r\n";
        else for (size_t i = 1; i < args.size(); ++i) {
            std::string path = JoinPath(process.cwd, args[i]); int result = 0;
            if (name == "mkdir") result = mkdir(path.c_str(), 0700);
            else if (name == "touch") { int fd = open(path.c_str(), O_CREAT | O_WRONLY, 0600); result = fd < 0 ? -1 : close(fd); }
            else if (name == "rm") result = unlink(path.c_str());
            else result = rmdir(path.c_str());
            if (result != 0) out << name << ": " << path << ": " << strerror(errno) << "\r\n";
        }
    } else if (name == "cp" || name == "mv") {
        if (args.size() < 3) out << name << ": source and destination required\r\n";
        else {
            std::string source = JoinPath(process.cwd, args[1]); std::string target = JoinPath(process.cwd, args[2]);
            bool ok = name == "mv" ? rename(source.c_str(), target.c_str()) == 0 : CopyFile(source, target);
            if (!ok) out << name << ": " << strerror(errno) << "\r\n";
        }
    } else if (name == "stat") {
        if (args.size() < 2) out << "stat: missing path\r\n";
        else { struct stat info {}; std::string path = JoinPath(process.cwd, args[1]);
            if (lstat(path.c_str(), &info) != 0) out << "stat: " << strerror(errno) << "\r\n";
            else out << FileMode(info.st_mode) << " size=" << info.st_size << " uid=" << info.st_uid << " gid=" << info.st_gid << " " << path << "\r\n"; }
    } else if (name == "wc") {
        if (args.size() < 2) out << "wc: missing file\r\n";
        else { std::string data = ReadFile(JoinPath(process.cwd, args[1]));
            size_t lines = std::count(data.begin(), data.end(), '\n'); std::istringstream input(data); size_t words = 0; std::string word;
            while (input >> word) ++words; out << lines << " " << words << " " << data.size() << " " << args[1] << "\r\n"; }
    } else if (name == "grep") {
        if (args.size() < 3) out << "grep: pattern and file required\r\n";
        else { std::istringstream input(ReadFile(JoinPath(process.cwd, args[2]))); std::string line;
            while (std::getline(input, line)) if (line.find(args[1]) != std::string::npos) out << line << "\r\n"; }
    } else if (name == "ping") {
        int count = 3; std::string host;
        for (size_t i = 1; i < args.size(); ++i) { if (args[i] == "-c" && i + 1 < args.size()) count = std::max(1, std::min(10, std::atoi(args[++i].c_str()))); else host = args[i]; }
        out << (host.empty() ? "usage: ping [-c count] host\r\n" : PingHost(host, count));
    } else if (name == "nslookup") {
        out << (args.size() < 2 ? "usage: nslookup host\r\n" : ResolveHost(args[1]));
    } else if (name == "ip") {
        out << NetworkAddresses();
    } else if (name == "ssh") {
        return BeginSsh(process, args);
    } else {
        out << name << ": unavailable in the application sandbox shell; type help\r\n";
    }
    out << BuiltinPrompt(process);
    return out.str();
}

bool SetWindowSize(int fd, int32_t cols, int32_t rows)
{
    winsize size {};
    size.ws_col = static_cast<unsigned short>(cols > 0 ? cols : 80);
    size.ws_row = static_cast<unsigned short>(rows > 0 ? rows : 24);
    return ioctl(fd, TIOCSWINSZ, &size) == 0;
}

void ConfigureChild(const std::string& workingDirectory)
{
    if (!workingDirectory.empty()) chdir(workingDirectory.c_str());
    setenv("HOME", workingDirectory.empty() ? "/data/storage/el2/base/files" : workingDirectory.c_str(), 1);
    setenv("PWD", workingDirectory.empty() ? "/data/storage/el2/base/files" : workingDirectory.c_str(), 1);
    setenv("TMPDIR", "/data/storage/el2/base/cache", 1);
    setenv("TERM", "xterm-256color", 1);
    setenv("PATH", "/system/bin:/system/xbin:/bin", 1);
}

[[noreturn]] void ExecShell(int statusFd, const std::string& workingDirectory)
{
    ConfigureChild(workingDirectory);
    execl("/system/bin/sh", "sh", "-i", static_cast<char*>(nullptr));
    execl("/bin/sh", "sh", "-i", static_cast<char*>(nullptr));
    int savedErrno = errno;
    (void)write(statusFd, &savedErrno, sizeof(savedErrno));
    _exit(127);
}

bool ConfirmExec(int statusFd, pid_t pid)
{
    pollfd item {statusFd, POLLIN | POLLHUP, 0};
    int ready = poll(&item, 1, 800);
    int childErrno = 0;
    ssize_t count = ready > 0 ? read(statusFd, &childErrno, sizeof(childErrno)) : -1;
    close(statusFd);
    if (ready > 0 && count == 0) return true; // close-on-exec closed the status pipe.
    if (ready == 0) return true; // A running shell may not close immediately on older libc builds.
    kill(pid, SIGKILL);
    waitpid(pid, nullptr, 0);
    errno = count > 0 ? childErrno : ECHILD;
    return false;
}

bool SpawnPty(const std::string& workingDirectory, int32_t cols, int32_t rows, LocalProcess& process)
{
    int master = posix_openpt(O_RDWR | O_NOCTTY | O_CLOEXEC);
    if (master < 0 || grantpt(master) != 0 || unlockpt(master) != 0) {
        if (master >= 0) close(master);
        return false;
    }
    char* slaveName = ptsname(master);
    if (slaveName == nullptr) { close(master); return false; }
    int statusPipe[2] {-1, -1};
    if (pipe2(statusPipe, O_CLOEXEC) != 0) { close(master); return false; }
    SetWindowSize(master, cols, rows);
    pid_t pid = fork();
    if (pid < 0) { close(master); close(statusPipe[0]); close(statusPipe[1]); return false; }
    if (pid == 0) {
        close(statusPipe[0]);
        setsid();
        int slave = open(slaveName, O_RDWR);
        if (slave < 0) {
            int savedErrno = errno;
            (void)write(statusPipe[1], &savedErrno, sizeof(savedErrno));
            _exit(126);
        }
        ioctl(slave, TIOCSCTTY, 0);
        dup2(slave, STDIN_FILENO);
        dup2(slave, STDOUT_FILENO);
        dup2(slave, STDERR_FILENO);
        if (slave > STDERR_FILENO) close(slave);
        close(master);
        ExecShell(statusPipe[1], workingDirectory);
    }
    close(statusPipe[1]);
    if (!ConfirmExec(statusPipe[0], pid)) { close(master); return false; }
    int flags = fcntl(master, F_GETFL, 0);
    fcntl(master, F_SETFL, flags | O_NONBLOCK);
    process = {master, master, pid, true, false, workingDirectory, "", ""};
    return true;
}

bool SpawnPipes(const std::string& workingDirectory, LocalProcess& process)
{
    int input[2] {-1, -1};
    int output[2] {-1, -1};
    int status[2] {-1, -1};
    if (pipe2(input, O_CLOEXEC) != 0 || pipe2(output, O_CLOEXEC) != 0 || pipe2(status, O_CLOEXEC) != 0) {
        for (int fd : {input[0], input[1], output[0], output[1], status[0], status[1]}) if (fd >= 0) close(fd);
        return false;
    }
    pid_t pid = fork();
    if (pid < 0) {
        for (int fd : {input[0], input[1], output[0], output[1], status[0], status[1]}) close(fd);
        return false;
    }
    if (pid == 0) {
        close(input[1]); close(output[0]); close(status[0]);
        dup2(input[0], STDIN_FILENO);
        dup2(output[1], STDOUT_FILENO);
        dup2(output[1], STDERR_FILENO);
        if (input[0] > STDERR_FILENO) close(input[0]);
        if (output[1] > STDERR_FILENO) close(output[1]);
        ExecShell(status[1], workingDirectory);
    }
    close(input[0]); close(output[1]); close(status[1]);
    if (!ConfirmExec(status[0], pid)) { close(input[1]); close(output[0]); return false; }
    int flags = fcntl(output[0], F_GETFL, 0);
    fcntl(output[0], F_SETFL, flags | O_NONBLOCK);
    process = {output[0], input[1], pid, false, false, workingDirectory, "", ""};
    return true;
}
}

std::string OpenLocalShell(const std::string& workingDirectory, int32_t cols, int32_t rows)
{
    LocalProcess process {-1, -1, -1, false, false, workingDirectory, "", ""};
    if (!SpawnPty(workingDirectory, cols, rows, process) && !SpawnPipes(workingDirectory, process)) {
        process.builtin = true;
        process.cwd = workingDirectory.empty() ? "/data/storage/el2/base/files" : workingDirectory;
        process.output = "OpenTabSSH sandbox shell\r\nFull system shell is blocked by HarmonyOS application isolation.\r\n" +
            BuiltinPrompt(process);
    }
    std::string id = (process.builtin ? "sandbox-" : "local-") + std::to_string(g_sequence.fetch_add(1));
    std::lock_guard<std::mutex> lock(g_mutex);
    g_processes[id] = process;
    return id;
}

NativeResult WriteLocalShell(const std::string& channelId, const std::string& data)
{
    std::lock_guard<std::mutex> lock(g_mutex);
    auto item = g_processes.find(channelId);
    if (item == g_processes.end()) return {false, 404, "local shell is closed", ""};
    if (item->second.builtin) {
        if (!item->second.sshChannel.empty()) {
            if (data.find('\x1d') != std::string::npos) {
                item->second.output += "\r\nSSH session detached.\r\n";
                ClearSsh(item->second);
                item->second.output += BuiltinPrompt(item->second);
                return Success();
            }
            return Write(item->second.sshChannel, data);
        }
        for (char ch : data) {
            if (ch == '\x03') { item->second.input.clear(); item->second.output += "^C\r\n" + BuiltinPrompt(item->second); }
            else if (ch == '\x7f' || ch == '\b') { if (!item->second.input.empty()) { item->second.input.pop_back(); item->second.output += "\b \b"; } }
            else if (ch == '\r' || ch == '\n') {
                if (item->second.sshStage == 1) {
                    item->second.sshPassword = item->second.input;
                    std::string profile = "{\"host\":\"" + EscapeJsonText(item->second.sshHost) +
                        "\",\"port\":" + std::to_string(item->second.sshPort) + ",\"username\":\"" +
                        EscapeJsonText(item->second.sshUser) + "\",\"authType\":\"password\",\"password\":\"" +
                        EscapeJsonText(item->second.sshPassword) + "\",\"ipMode\":\"auto\",\"timeoutMilliseconds\":10000}";
                    item->second.sshSession = CreateSession(std::move(profile));
                    item->second.sshStage = 0;
                    item->second.output += "\r\n" + CompleteSshConnect(item->second, false);
                } else if (item->second.sshStage == 2) {
                    std::string answer = item->second.input;
                    item->second.output += answer + "\r\n";
                    if (answer == "yes" || answer == "y") item->second.output += CompleteSshConnect(item->second, true);
                    else { item->second.output += "Host key rejected.\r\n"; ClearSsh(item->second); item->second.output += BuiltinPrompt(item->second); }
                } else {
                    item->second.output += "\r\n" + RunBuiltin(item->second, item->second.input);
                }
                item->second.input.clear();
            } else if (static_cast<unsigned char>(ch) >= 0x20) {
                item->second.input.push_back(ch);
                if (item->second.sshStage != 1) item->second.output.push_back(ch);
            }
        }
        return Success();
    }
    ssize_t written = write(item->second.writeFd, data.data(), data.size());
    if (written >= 0 && !item->second.pty) item->second.output += data;
    return written < 0 ? Error("local shell write failed") : Success();
}

NativeResult ReadLocalShell(const std::string& channelId)
{
    std::lock_guard<std::mutex> lock(g_mutex);
    auto item = g_processes.find(channelId);
    if (item == g_processes.end()) return {false, 404, "local shell is closed", ""};
    std::string output = std::move(item->second.output);
    item->second.output.clear();
    if (item->second.builtin) {
        if (!item->second.sshChannel.empty()) {
            NativeResult remote = Read(item->second.sshChannel);
            output += remote.data;
            if (!remote.ok || remote.message == "eof") {
                output += "\r\nConnection to " + item->second.sshHost + " closed.\r\n";
                ClearSsh(item->second);
                output += BuiltinPrompt(item->second);
            }
        }
        return Success(output);
    }
    char buffer[4096];
    for (;;) {
        ssize_t count = read(item->second.readFd, buffer, sizeof(buffer));
        if (count > 0) output.append(buffer, static_cast<size_t>(count));
        else if (count < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) break;
        else if (count == 0 || (count < 0 && errno == EIO)) return {true, 0, "eof", output};
        else if (count < 0) return Error("local shell read failed");
    }
    return Success(output);
}

NativeResult ResizeLocalShell(const std::string& channelId, int32_t cols, int32_t rows)
{
    std::lock_guard<std::mutex> lock(g_mutex);
    auto item = g_processes.find(channelId);
    if (item == g_processes.end()) return {false, 404, "local shell is closed", ""};
    if (item->second.builtin && !item->second.sshChannel.empty()) return Resize(item->second.sshChannel, cols, rows);
    if (!item->second.pty || item->second.builtin) return Success();
    return SetWindowSize(item->second.readFd, cols, rows) ? Success() : Error("local shell resize failed");
}

NativeResult CloseLocalShell(const std::string& channelId)
{
    LocalProcess process {-1, -1, -1, false, false, "", "", ""};
    {
        std::lock_guard<std::mutex> lock(g_mutex);
        auto item = g_processes.find(channelId);
        if (item == g_processes.end()) return Success();
        process = item->second;
        g_processes.erase(item);
    }
    if (process.readFd >= 0) close(process.readFd);
    if (process.writeFd >= 0 && process.writeFd != process.readFd) close(process.writeFd);
    if (process.builtin) ClearSsh(process);
    if (process.pid > 0) { kill(process.pid, SIGHUP); waitpid(process.pid, nullptr, WNOHANG); }
    return Success();
}
}
