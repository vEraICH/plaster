# Decision 19: a container tells plaster its name with a setting

2 January 2027. Decided by the owner, on the architect's proposal. Asked for by the Designer, in issue #163, for [the morning check](../design/ux/morning-check.md) and [the first run](../design/ux/first-run.md).

## Decision

1. **A container tells plaster its name with an environment setting, such as `PLASTER_NAME=web-api`.** It is one line in a compose file. Runs with the same name are the same container to plaster, and "the last run" is the newest earlier run with that name. The setting's exact name is fixed when it is built.
2. **Without the setting, plaster cannot compare.** plastermon says so, says how to give the container a name, and marks nothing as new or as known.
3. **plastermon shows the name as what the container said of itself.** An image can set it too, and nothing tells that apart from a person setting it.

## Why

- **Docker does not hand the name over.** A runtime gets the container's ID, which is new at every run, and a hostname that is the first 12 characters of that ID. The name, the image's name and the labels are not in what arrives ([what Docker sends](../reports/2027-01-what-docker-sends.md)).
- **The environment does arrive**, and [decision 17](0017-what-the-first-research-round-changed.md) already uses it to name the rule file. One carrier for both is one thing to explain.
- **The design needs it.** "New since the last run" needs a last run, and "once it is marked seen, the container is known" needs the container to be the same one tomorrow.

## What was not chosen

- **Research first,** for something Docker already hands over. Nothing was found in the recorded files, and the design would wait.
- **plastermon asks Docker for the name.** No setting to write. But plastermon would need access to Docker, plaster would depend on Docker being asked, and Docker forgets a container once it is removed.

## What this costs, and what stays open

- Every user writes one line for each container. plaster without it still runs and still watches: it only cannot compare.
- **An image that calls itself `db` would be compared with `db`'s past**, and what is new for it could look known. Showing the name as a claim is the first answer. Whether the machine's owner can fix a container's name, as the allowed folders fix where a rule file may come from, is not designed.
- What makes one thing in a run the same thing as in the run before, a file by its path or by its folder, is a research question the Designer keeps.
- It is built with watching, in 0.2.0.
