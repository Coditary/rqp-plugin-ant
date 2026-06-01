return {
  name = "ant outdated empty",
  request = {
    action = "outdated",
    system = "ant",
  },
  fakeExec = {},
  expect = {
    success = true,
    events = { "outdated" },
    resultCount = 0,
  }
}
