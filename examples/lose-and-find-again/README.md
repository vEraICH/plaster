# lose-and-find-again

A stand-in for plaster, and any number of stand-ins for plastermon. The service is killed, stopped, replaced and started twice, and each monitor says plainly when it is no longer live, and finds the service again by itself.

What the code teaches: [the examples guide](../README.md#losing-plaster-and-finding-it-again). What it was evidence for: [the report](../../docs/reports/2027-01-when-plastermon-loses-plaster.md).

## Running it

It needs no root and changes nothing outside the folder it is given. By hand, in three terminals:

```sh
cd examples/lose-and-find-again
mkdir -m 700 /tmp/again

blood run again.service.main -- /tmp/again web-1     # type: open /etc/hosts
blood run again.monitor.main -- /tmp/again           # twice, in two terminals
```

Stop the service with Ctrl-C and start it again, with the same name or with another. Type `end` to end it in good order.

Or let `drive.py` do everything that goes wrong. It takes about 30 seconds, and ends with status 1 if something was not as expected:

```sh
blood build again.service.main -o /tmp/again/service
blood build again.monitor.main -o /tmp/again/monitor
python3 drive.py /tmp/again/service /tmp/again/monitor
```

`package.blood` takes plaster's `protocol` package from this repository at one commit. So the first build needs the network, and a later change to `protocol` does not change this example.

## Checked

One row for each time this example was run against a version of Blood. Newest first. When a new Blood breaks it, the row says what broke and what the fix was.

| Date | Blood | Where | What was run | Result |
|---|---|---|---|---|
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | After the review: `blood check`, `blood lint` (0 findings), `blood test` (17 passed), both programs built, and `drive.py` three times on a quiet machine and three times with 16 busy programs on 4 processors | Passed, all six times. The row below passed even with no notice ever sent, because the quiet question hid it. Now news must arrive within 1.5 seconds. |
| 2027-01-02 | 0.0.30 | Linux x86-64, kernel 6.18 | `blood pkg lock`, `blood check`, `blood lint` (0 findings), `blood test` (15 passed), both programs built, and `drive.py` three times | Passed, all three times. Refused on the way: a dependency by path on a package of another workspace, so `protocol` comes from a commit. And a `?` between making a list of sockets and using it up. |
