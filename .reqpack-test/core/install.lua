return {
  name = "ant install dependency",
  fixtureRoot = "/tmp/opencode/ant-install-case",
  request = {
    action = "install",
    system = "ant",
    flags = { "data-root=/tmp/opencode/ant-install-case/.reqpack-data/ant" },
    packages = {
      { name = "commons-lang:commons-lang", version = "2.6" }
    },
  },
  fixtureDirs = {
    ".reqpack-data/ant",
    ".reqpack-data/ant/state",
    ".reqpack-data/ant/downloads",
    ".reqpack-data/ant/workspace",
    ".reqpack-data/ant/reports",
    ".reqpack-data/ant/ivy-home",
    ".reqpack-data/ant/query/search",
    ".reqpack-data/ant/query/info",
  },
  fakeExec = {
    {
      match = "cat /tmp/opencode/ant-install-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "command -v ant >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "command -v curl >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "curl -fsSL https://repo1.maven.org/maven2/org/apache/ivy/ivy/2.5.3/ivy-2.5.3.jar -o /tmp/opencode/ant-install-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "cat /tmp/opencode/ant-install-case/.reqpack-data/ant/state/packages.json",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "ant -f /tmp/opencode/ant-install-case/.reqpack-data/ant/workspace/build.xml -nouserlib -noclasspath -lib /tmp/opencode/ant-install-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar -Divy.settings.file=/tmp/opencode/ant-install-case/.reqpack-data/ant/workspace/ivysettings.xml -Divy.dep.file=/tmp/opencode/ant-install-case/.reqpack-data/ant/workspace/ivy.xml -Divy.default.ivy.user.dir=/tmp/opencode/ant-install-case/.reqpack-data/ant/ivy-home retrieve-all",
      exitCode = 0,
      stdout = "ant ivy retrieve ok\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "command -v ant >/dev/null 2>&1",
      "cat /tmp/opencode/ant-install-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      "command -v curl >/dev/null 2>&1",
      "curl -fsSL https://repo1.maven.org/maven2/org/apache/ivy/ivy/2.5.3/ivy-2.5.3.jar -o /tmp/opencode/ant-install-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar",
      "cat /tmp/opencode/ant-install-case/.reqpack-data/ant/state/packages.json",
      "ant -f /tmp/opencode/ant-install-case/.reqpack-data/ant/workspace/build.xml -nouserlib -noclasspath -lib /tmp/opencode/ant-install-case/.reqpack-data/ant/downloads/ivy-2.5.3.jar -Divy.settings.file=/tmp/opencode/ant-install-case/.reqpack-data/ant/workspace/ivysettings.xml -Divy.dep.file=/tmp/opencode/ant-install-case/.reqpack-data/ant/workspace/ivy.xml -Divy.default.ivy.user.dir=/tmp/opencode/ant-install-case/.reqpack-data/ant/ivy-home retrieve-all"
    },
    events = { "installed", "success" },
    stdout = {
      "ant ivy retrieve ok\n"
    },
  }
}
