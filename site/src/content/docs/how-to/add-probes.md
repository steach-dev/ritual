---
title: "How to add probes to a contract"
description: "Prove a criterion by running a command or sending an HTTP request."
sidebar:
  label: Add probes
  order: 3
---

A probe proves a criterion by running the program. Set the criterion's `verify` to `probe` or
`http_probe`, and name its `id` in the probe.

## A command

```yaml
probes:
  - criterion: A1
    run: "dart run bin/greet.dart Ada"
    exit: 0
    stdout_contains: "Hello, Ada"
```

The command runs through `sh` in the project folder. It has no timeout, so use an HTTP probe for
anything that keeps running.

## An HTTP request

For Dart Frog, Shelf, Jaspr (server mode) and Serverpod servers:

```yaml
http_probes:
  - criterion: A2
    method: POST
    path: /greetings
    json: {name: "Ada"}
    expect:
      status: 201
      json_subset: {name: "Ada"}
```

Ritual starts the server on a free port and passes it as `PORT`
(`SERVERPOD_API_SERVER_PORT` for Serverpod). Your server must read it.

## A server that needs a database

Put a `compose.yaml` or `docker-compose.yaml` in a Serverpod project. Ritual starts the services
before tests and probes, and stops them if it started them. Volumes are kept.
