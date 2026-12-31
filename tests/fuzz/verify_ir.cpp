#include "verify_ir.hpp"

#include <cerrno>
#include <csignal>
#include <spawn.h>
#include <stddef.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

extern char** environ;

namespace noria::fuzz {

  namespace {

    // Writes all of `text` to `fd`. Stops quietly if the reader has gone away: the exit
    // status of opt then says what happened.
    void writeAll(int fd, std::string_view text) {
      while (!text.empty()) {
        const ssize_t written = write(fd, text.data(), text.size());
        if (written < 0) {
          if (errno == EINTR) {
            continue;
          }
          return;
        }
        text.remove_prefix(static_cast<size_t>(written));
      }
    }

  } // namespace

  IrCheck checkIr(std::string_view ir, const char* optPath) {
    // If opt exits before reading everything, the write must fail with EPIPE instead of
    // killing this process.
    static const bool sigpipeIgnored = (std::signal(SIGPIPE, SIG_IGN), true);
    (void)sigpipeIgnored;

    int toOpt[2];
    if (pipe(toOpt) != 0) {
      return IrCheck::ToolFailed;
    }

    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_init(&actions);
    posix_spawn_file_actions_adddup2(&actions, toOpt[0], STDIN_FILENO);
    posix_spawn_file_actions_addclose(&actions, toOpt[0]);
    posix_spawn_file_actions_addclose(&actions, toOpt[1]);

    // posix_spawn takes `char* const[]` but does not modify the strings.
    char verifyFlag[] = "-passes=verify";
    char noOutputFlag[] = "-disable-output";
    char stdinFlag[] = "-";
    char* const arguments[] = {const_cast<char*>(optPath), verifyFlag, noOutputFlag, stdinFlag,
                               nullptr};

    pid_t child = 0;
    const int spawnError = posix_spawn(&child, optPath, &actions, nullptr, arguments, environ);
    posix_spawn_file_actions_destroy(&actions);
    close(toOpt[0]);
    if (spawnError != 0) {
      close(toOpt[1]);
      return IrCheck::ToolFailed;
    }

    writeAll(toOpt[1], ir);
    close(toOpt[1]);

    int status = 0;
    while (waitpid(child, &status, 0) < 0) {
      if (errno != EINTR) {
        return IrCheck::ToolFailed;
      }
    }

    if (!WIFEXITED(status)) {
      return IrCheck::ToolFailed;
    }
    switch (WEXITSTATUS(status)) {
      case 0:
        return IrCheck::Valid;
      case 1:
        return IrCheck::Invalid;
      default:
        return IrCheck::ToolFailed;
    }
  }

} // namespace noria::fuzz
