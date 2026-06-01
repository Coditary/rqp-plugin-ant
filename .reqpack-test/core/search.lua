return {
  name = "ant search fallback maven central",
  fixtureRoot = "/tmp/opencode/ant-search-case",
  request = {
    action = "search",
    system = "ant",
    prompt = "commons-lang",
    flags = { "data-root=/tmp/opencode/ant-search-case/.reqpack-data/ant" },
  },
  fixtureDirs = {
    ".reqpack-data/ant",
    ".reqpack-data/ant/query/search",
    ".reqpack-data/ant/query/info",
  },
  fakeExec = {
    {
      match = "command -v ant >/dev/null 2>&1",
      exitCode = 127,
      stdout = "",
      stderr = "",
      success = false,
    },
    {
      match = "cat /tmp/opencode/ant-search-case/.reqpack-data/ant/query/search/commons-lang.json",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "cat /tmp/opencode/ant-search-case/.reqpack-data/ant/query/search/commons-lang.json.ts",
      exitCode = 1,
      stdout = "",
      stderr = "cat: missing\n",
      success = false,
    },
    {
      match = "curl -fsSL -H 'Accept: application/json' 'https://search.maven.org/solrsearch/select?rows=10&wt=json&q=commons-lang'",
      exitCode = 0,
      stdout = [[{"response":{"docs":[{"id":"commons-lang:commons-lang","g":"commons-lang","a":"commons-lang","latestVersion":"2.6","p":"jar"}]}}]],
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "command -v ant >/dev/null 2>&1",
      "cat /tmp/opencode/ant-search-case/.reqpack-data/ant/query/search/commons-lang.json",
      "cat /tmp/opencode/ant-search-case/.reqpack-data/ant/query/search/commons-lang.json.ts",
      "curl -fsSL -H 'Accept: application/json' 'https://search.maven.org/solrsearch/select?rows=10&wt=json&q=commons-lang'"
    },
    events = { "searched" },
    resultCount = 1,
    resultName = "commons-lang:commons-lang",
    resultVersion = "2.6",
  }
}
