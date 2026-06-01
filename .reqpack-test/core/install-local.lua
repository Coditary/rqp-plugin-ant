return {
  name = "ant install local unsupported",
  request = {
    action = "installLocal",
    system = "ant",
    localPath = "./local-artifact.zip",
  },
  fakeExec = {},
  expect = {
    success = false,
    events = { "failed", "unavailable" },
  }
}
