#ifndef OPENTABSSH_LOCAL_SHELL_H
#define OPENTABSSH_LOCAL_SHELL_H

#include "native_ssh_core.h"

namespace opentabssh {
std::string OpenLocalShell(const std::string& workingDirectory, int32_t cols, int32_t rows);
NativeResult WriteLocalShell(const std::string& channelId, const std::string& data);
NativeResult ReadLocalShell(const std::string& channelId);
NativeResult ResizeLocalShell(const std::string& channelId, int32_t cols, int32_t rows);
NativeResult CloseLocalShell(const std::string& channelId);
}

#endif
