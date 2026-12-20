import { deepEqual, equal } from "node:assert/strict"

import type { MediaSnapshot } from "#player/media"
import { BUFFER_HIGH, BUFFER_LOW, playback_transitions } from "#player/reducer"
import type { PlaybackAction, PlaybackEffects } from "#player/reducer"
import { run_cases } from "./test_utils.ts"

type Step = Readonly<{
  action: readonly PlaybackAction[]
  expected: PlaybackEffects
}>
type Case = Readonly<{
  name: string
  position?: number
  steps: readonly Step[]
}>

const failure = new Error("transport failed")
const RESUME_AT = BUFFER_HIGH - BUFFER_LOW + 1

Object.defineProperty(globalThis, "MediaError", {
  value: { MEDIA_ERR_ABORTED: 1 },
})

const snapshot = (overrides: Partial<MediaSnapshot> = {}): MediaSnapshot => ({
  buffered: [],
  duration: 200,
  error: undefined,
  metadata: true,
  paused: true,
  seeking: false,
  time: 0,
  ...overrides,
})

const source_opened = (position = 0): Step => ({
  action: [{ type: "source_opened" }],
  expected: {
    control: { type: "request", request: { frontier: position, position } },
    seek: position,
  },
})

const quota_steps: readonly Step[] = [
  source_opened(40),
  {
    action: [{ type: "seeked", current: snapshot({ time: 40 }) }],
    expected: {},
  },
  {
    action: [
      {
        type: "buffered",
        current: snapshot({ buffered: [[40, 80]], time: 50 }),
      },
    ],
    expected: {},
  },
  {
    action: [
      {
        type: "buffer_full",
        playable: true,
        current: snapshot({ buffered: [[40, 80]], time: 50 }),
      },
    ],
    expected: { control: { type: "pause" } },
  },
]

const cases: readonly Case[] = [
  ...[false, true].map((seeking): Case => ({
    name: `waiting before the first buffered frame corrects time while seeking=${seeking}`,
    position: 10,
    steps: [
      source_opened(10),
      {
        action: [
          {
            type: "waiting",
            current: snapshot({ time: 10, buffered: [[10.05, 30]], seeking }),
          },
        ],
        expected: { seek: 10.05 },
      },
      {
        action: [
          {
            type: "seeked",
            current: snapshot({ time: 10.06, buffered: [[10.05, 30]] }),
          },
        ],
        expected: {},
      },
    ],
  })),
  ...(
    [
      {
        name: "a missing playhead",
        buffered: [[4942.022949, 5000.152587]],
        position: 4930.231,
      },
      {
        name: "a playhead in a separate retained range",
        buffered: [
          [4920, 4940],
          [4942.022949, 5000.152587],
        ],
        position: 4940,
      },
    ] as const
  ).map(({ name, buffered, position }): Case => {
    const current = snapshot({
      time: 4930.231,
      duration: 5000,
      buffered,
    })
    const request: PlaybackEffects = {
      control: { type: "request", request: { frontier: position, position } },
    }
    return {
      name: `new requests follow ${name} instead of an unrelated future frontier`,
      position: 4880,
      steps: [
        source_opened(4880),
        {
          action: [
            {
              type: "seeked",
              current: snapshot({
                time: 4880,
                duration: 5000,
                buffered: [[4880, 4966]],
              }),
            },
          ],
          expected: { control: { type: "pause" } },
        },
        { action: [{ type: "progress", current }], expected: request },
        { action: [{ type: "progress", current }], expected: {} },
        {
          action: [{ type: "request_finished" }],
          expected: { buffer: { type: "end" } },
        },
        { action: [{ type: "request_retry", current }], expected: request },
      ],
    }
  }),
  {
    name: "a resume effect consumes intent before playback success is observed",
    steps: [
      source_opened(),
      {
        action: [{ type: "source_closed", position: 0, paused: false }],
        expected: { control: { type: "rebuild" } },
      },
      source_opened(),
      {
        action: [{ type: "canplay", current: snapshot() }],
        expected: { play: true },
      },
      {
        action: [{ type: "waiting", current: snapshot() }],
        expected: {},
      },
      {
        action: [{ type: "canplay", current: snapshot() }],
        expected: {},
      },
    ],
  },
  ...[10, 10.05].map((time): Case => ({
    name: `the normalized seek target 10.05 is applied for native time ${time}`,
    position: 50,
    steps: [
      source_opened(50),
      {
        action: [
          {
            type: "seeked",
            current: snapshot({ buffered: [[10.05, 100]], time: 50 }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[10.05, 100]],
              time,
              seeking: true,
            }),
          },
        ],
        expected: {
          control: { type: "pause" },
          persist: 10.05,
          ...(time === 10.05 ? {} : { seek: 10.05 }),
        },
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[10.05, 100]],
              time: 10.05,
              seeking: true,
            }),
          },
        ],
        expected: time === 10.05 ? { persist: 10.05 } : {},
      },
      {
        action: [
          {
            type: "seeked",
            current: snapshot({ buffered: [[10.05, 100]], time: 10.05 }),
          },
        ],
        expected: {},
      },
    ],
  })),
  ...[1, 2].map((frames): Case => {
    const end = BUFFER_HIGH + frames / 30
    return {
      name: `native 30fps end ${end} reaches high water regardless of request rounding`,
      steps: [
        source_opened(),
        { action: [{ type: "seeked", current: snapshot() }], expected: {} },
        {
          action: [
            {
              type: "buffered",
              current: snapshot({ buffered: [[0, end]] }),
            },
          ],
          expected: {},
        },
        {
          action: [{ type: "bytes_received", bytes: new Uint8Array([1]) }],
          expected: { control: { type: "pause" } },
        },
        {
          action: [
            {
              type: "progress",
              current: snapshot({
                buffered: [[0, end]],
                time: end - BUFFER_LOW,
              }),
            },
          ],
          expected: {},
        },
        {
          action: [
            {
              type: "progress",
              current: snapshot({
                buffered: [[0, end]],
                time: end - BUFFER_LOW + 0.01,
              }),
            },
          ],
          expected: {
            control: {
              type: "request",
              request: {
                frontier: Math.round(end * 1_000) / 1_000,
                position: Math.round(end * 1_000) / 1_000,
              },
            },
          },
        },
      ],
    }
  }),
  {
    name: "rounding tolerance does not attach a new frontier to an older range across a real gap",
    position: 60.05,
    steps: [
      source_opened(60.05),
      {
        action: [
          {
            type: "seeked",
            current: snapshot({
              buffered: [
                [0, 60],
                [60.1, 140.1],
              ],
              time: 60.11,
            }),
          },
        ],
        expected: { control: { type: "pause" } },
      },
    ],
  },
  {
    name: "quota holds acquisition through buffered seeks until half the playable buffer is consumed",
    position: 40,
    steps: [
      ...quota_steps,
      {
        action: [
          {
            type: "progress",
            current: snapshot({ buffered: [[40, 80]], time: 50 }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[40, 80]], time: 50 }),
          },
        ],
        expected: { persist: 50 },
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[40, 80]],
              time: 55,
              seeking: true,
            }),
          },
        ],
        expected: { persist: 55 },
      },
      {
        action: [
          {
            type: "seeked",
            current: snapshot({ buffered: [[40, 80]], time: 55 }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[40, 80]], time: 65 }),
          },
        ],
        expected: { persist: 65 },
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[40, 80]], time: 65.001 }),
          },
        ],
        expected: {
          control: { type: "request", request: { frontier: 80, position: 80 } },
          persist: 65.001,
        },
      },
      {
        action: [
          {
            type: "waiting",
            current: snapshot({ buffered: [[40, 80]], time: 65.001 }),
          },
        ],
        expected: {},
      },
    ],
  },
  {
    name: "an unbuffered seek overrides quota hysteresis without forgetting the learned capacity",
    position: 40,
    steps: [
      ...quota_steps,
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[40, 80]],
              time: 10,
              seeking: true,
            }),
          },
        ],
        expected: {
          control: { type: "request", request: { frontier: 10, position: 10 } },
          persist: 10,
        },
      },
      {
        action: [{ type: "seeked", current: snapshot({ time: 10 }) }],
        expected: {},
      },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[10, 30]], time: 10 }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_finished" }],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          {
            type: "progress",
            current: snapshot({ buffered: [[10, 30]], time: 10 }),
          },
        ],
        expected: {},
      },
    ],
  },
  {
    name: "a new source resets the low-water threshold learned from quota",
    position: 40,
    steps: [
      ...quota_steps,
      {
        action: [{ type: "source_closed", position: 50, paused: true }],
        expected: { control: { type: "rebuild" } },
      },
      source_opened(50),
      {
        action: [{ type: "seeked", current: snapshot({ time: 50 }) }],
        expected: {},
      },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[50, 70]], time: 50 }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            type: "request_retry",
            current: snapshot({ buffered: [[50, 70]], time: 50 }),
          },
        ],
        expected: {
          control: { type: "request", request: { frontier: 70, position: 70 } },
        },
      },
    ],
  },
  ...[false, true].map((paused): Case => ({
    name: `source replacement ${paused ? "preserves a user pause" : "resumes once after its seek settles"}`,
    position: 40,
    steps: [
      source_opened(40),
      {
        action: [{ type: "canplay", current: snapshot({ time: 40, paused }) }],
        expected: {},
      },
      {
        action: [{ type: "source_closed", position: 40, paused }],
        expected: { control: { type: "rebuild" } },
      },
      source_opened(40),
      {
        action: [
          {
            type: "loadedmetadata",
            current: snapshot({ metadata: false }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "canplay", current: snapshot() }],
        expected: { seek: 40 },
      },
      {
        action: [{ type: "seeked", current: snapshot({ time: 40 }) }],
        expected: paused ? {} : { play: true },
      },
      {
        action: [{ type: "canplay", current: snapshot({ time: 40 }) }],
        expected: {},
      },
    ],
  })),
  {
    name: "play intent survives a replacement that fails before it can resume",
    steps: [
      source_opened(),
      {
        action: [{ type: "seeked", current: snapshot({ paused: false }) }],
        expected: {},
      },
      {
        action: [{ type: "source_closed", position: 0, paused: false }],
        expected: { control: { type: "rebuild" } },
      },
      source_opened(),
      {
        action: [{ type: "source_closed", position: 0, paused: true }],
        expected: { control: { type: "rebuild" } },
      },
      source_opened(),
      {
        action: [{ type: "canplay", current: snapshot() }],
        expected: { play: true },
      },
      { action: [{ type: "timeupdate", current: snapshot() }], expected: {} },
    ],
  },
  {
    name: "a failed complete tail still applies an unacknowledged startup seek",
    position: 141,
    steps: [
      source_opened(141),
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[141, 200]] }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            type: "request_retry",
            current: snapshot({ buffered: [[141, 200]] }),
          },
        ],
        expected: { buffer: { type: "end" }, seek: 141 },
      },
    ],
  },
  ...[200, 199.98, 199].map((end): Case => ({
    name: `a delayed retry at frontier ${end} respects completion without bypassing backoff`,
    position: 200 - BUFFER_HIGH + 1,
    steps: [
      source_opened(200 - BUFFER_HIGH + 1),
      {
        action: [
          {
            type: "seeked",
            current: snapshot({ time: 200 - BUFFER_HIGH + 1 }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({
              buffered: [[200 - BUFFER_HIGH + 1, end]],
              time: 200 - BUFFER_HIGH + 1,
            }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({
              buffered: [[200 - BUFFER_HIGH + 1, end]],
              time: end - BUFFER_LOW + 1,
            }),
          },
        ],
        expected: { persist: end - BUFFER_LOW + 1 },
      },
      {
        action: [
          {
            type: "request_retry",
            current: snapshot({
              buffered: [[200 - BUFFER_HIGH + 1, end]],
              time: end - BUFFER_LOW + 1,
            }),
          },
        ],
        expected:
          end >= 199.9
            ? { buffer: { type: "end" } }
            : {
                control: {
                  type: "request",
                  request: { frontier: end, position: end },
                },
              },
      },
    ],
  })),
  {
    name: "a retry with sufficient retained data waits for low water before continuing",
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[0, BUFFER_LOW]] }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            type: "request_retry",
            current: snapshot({ buffered: [[0, BUFFER_LOW]] }),
          },
        ],
        expected: { control: { type: "pause" } },
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[0, BUFFER_LOW]], time: 1 }),
          },
        ],
        expected: {
          control: {
            type: "request",
            request: { frontier: BUFFER_LOW, position: BUFFER_LOW },
          },
          persist: 1,
        },
      },
    ],
  },
  ...(["progress", "ended"] as const).map((type): Case => ({
    name: `${type} after successful EOF does not request beyond the acknowledged frontier`,
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[0, BUFFER_LOW - 1]] }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_finished" }],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          {
            type,
            current: snapshot({
              buffered: [[0, BUFFER_LOW - 1]],
              time: type === "ended" ? BUFFER_LOW - 1 : 0,
            }),
          },
        ],
        expected: {
          ...(type === "ended" ? { persist: 0 } : {}),
        },
      },
    ],
  })),
  ...[BUFFER_LOW - 1, BUFFER_HIGH].map((end): Case => ({
    name: `a buffered seek away from another request resumes its own range ending at ${end}`,
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[0, end]] }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[0, end]],
              time: 120,
              seeking: true,
            }),
          },
        ],
        expected: {
          control: {
            type: "request",
            request: { frontier: 120, position: 120 },
          },
          persist: 120,
        },
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[0, end]],
              time: 10,
              seeking: true,
            }),
          },
        ],
        expected: {
          control:
            end === BUFFER_HIGH
              ? { type: "pause" }
              : { type: "request", request: { frontier: end, position: end } },
          persist: 10,
        },
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({
              buffered: [[0, end]],
              time: Math.max(10, end - BUFFER_LOW + 1),
            }),
          },
        ],
        expected: {
          ...(end === BUFFER_HIGH
            ? {
                control: {
                  type: "request",
                  request: { frontier: end, position: end },
                } as const,
              }
            : {}),
          persist: Math.max(10, end - BUFFER_LOW + 1),
        },
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({
              buffered: [[0, end]],
              time: end,
              seeking: true,
            }),
          },
        ],
        expected: { persist: end },
      },
    ],
  })),
  ...[199.98, 199, BUFFER_LOW].map((end): Case => ({
    name: `successful EOF at ${end} stops acquisition even when declared duration is 200`,
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[0, end]] }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_finished" }],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          {
            type: "ended",
            current: snapshot({ buffered: [[0, end]], time: end }),
          },
        ],
        expected: {
          persist: 0,
        },
      },
    ],
  })),
  {
    name: "an empty successful tail stops retries after backpressure cancelled the original EOF",
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          { type: "buffered", current: snapshot({ buffered: [[0, 100]] }) },
        ],
        expected: {},
      },
      {
        action: [
          { type: "progress", current: snapshot({ buffered: [[0, 100]] }) },
        ],
        expected: { control: { type: "pause" } },
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[0, 100]], time: 60 }),
          },
        ],
        expected: {
          control: {
            type: "request",
            request: { frontier: 100, position: 100 },
          },
          persist: 60,
        },
      },
      {
        action: [{ type: "request_finished" }],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          {
            type: "request_retry",
            current: snapshot({ buffered: [[0, 100]], time: 60 }),
          },
        ],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          {
            type: "waiting",
            current: snapshot({ buffered: [[0, 100]], time: 100 }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "ended",
            current: snapshot({ buffered: [[0, 100]], time: 100 }),
          },
        ],
        expected: { persist: 0 },
      },
    ],
  },
  ...[0, 40].map((position): Case => ({
    name: `an empty successful startup response at ${position} still retries without buffered media`,
    position,
    steps: [
      source_opened(position),
      {
        action: [{ type: "seeked", current: snapshot({ time: position }) }],
        expected: {},
      },
      {
        action: [{ type: "request_finished" }],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          { type: "request_retry", current: snapshot({ time: position }) },
        ],
        expected: {
          control: {
            type: "request",
            request: { frontier: position, position },
          },
        },
      },
    ],
  })),
  {
    name: "a pending startup seek survives observations before recovery",
    position: 40,
    steps: [
      source_opened(40),
      {
        action: [{ type: "timeupdate", current: snapshot() }],
        expected: { seek: 40 },
      },
      {
        action: [{ type: "source_closed", position: 0, paused: true }],
        expected: { control: { type: "rebuild" } },
      },
      source_opened(40),
    ],
  },
  {
    name: "complete buffered media stays idle through tail playback and can be replayed",
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[0, 200]] }),
          },
        ],
        expected: {},
      },
      {
        action: [{ type: "request_finished" }],
        expected: { buffer: { type: "end" } },
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[0, 200]], time: 180 }),
          },
        ],
        expected: { persist: 180 },
      },
      {
        action: [
          {
            type: "ended",
            current: snapshot({ buffered: [[0, 200]], time: 200 }),
          },
        ],
        expected: { persist: 0 },
      },
      {
        action: [
          {
            type: "progress",
            current: snapshot({ buffered: [[0, 200]], time: 200 }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "seeking",
            current: snapshot({ seeking: true, time: 10 }),
          },
        ],
        expected: {
          control: { type: "request", request: { frontier: 10, position: 10 } },
          persist: 10,
        },
      },
    ],
  },
  ...[
    BUFFER_HIGH - BUFFER_LOW,
    BUFFER_HIGH - BUFFER_LOW + 0.001,
    RESUME_AT,
    BUFFER_HIGH,
  ].map((time): Case => ({
    name: `acknowledged backpressure at time ${time} keeps state and request effects aligned`,
    steps: [
      source_opened(),
      { action: [{ type: "seeked", current: snapshot() }], expected: {} },
      {
        action: [
          {
            type: "buffered",
            current: snapshot({ buffered: [[0, BUFFER_HIGH]] }),
          },
        ],
        expected: {},
      },
      {
        action: [
          {
            type: "timeupdate",
            current: snapshot({ buffered: [[0, BUFFER_HIGH]], time }),
          },
        ],
        expected: {
          control:
            time === BUFFER_HIGH - BUFFER_LOW
              ? { type: "pause" }
              : {
                  type: "request",
                  request: { frontier: BUFFER_HIGH, position: BUFFER_HIGH },
                },
          ...(time < BUFFER_HIGH ? { persist: time } : {}),
        },
      },
      {
        action: [
          {
            type: "waiting",
            current: snapshot({ buffered: [[0, BUFFER_HIGH]], time }),
          },
        ],
        expected: {},
      },
    ],
  })),
  {
    name: "source opening describes startup",
    position: 40,
    steps: [
      {
        action: [{ type: "source_opened" }],
        expected: {
          control: {
            request: { frontier: 40, position: 40 },
            type: "request",
          },
          seek: 40,
        },
      },
    ],
  },
  {
    name: "the low-water threshold does not request more data",
    steps: [
      source_opened(),
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            current: snapshot({ buffered: [[0, BUFFER_LOW]] }),
            type: "request_retry",
          },
        ],
        expected: { control: { type: "pause" } },
      },
    ],
  },
  {
    name: "below low water requests from the current stream",
    steps: [
      source_opened(),
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            current: snapshot({ buffered: [[0, BUFFER_LOW - 1]] }),
            type: "request_retry",
          },
        ],
        expected: {
          control: {
            request: { frontier: BUFFER_LOW - 1, position: BUFFER_LOW - 1 },
            type: "request",
          },
        },
      },
    ],
  },
  {
    name: "low water resumes at an advanced buffered frontier",
    steps: [
      source_opened(),
      {
        action: [
          {
            current: snapshot({ buffered: [[0, BUFFER_HIGH]] }),
            type: "progress",
          },
        ],
        expected: { control: { type: "pause" } },
      },
      {
        action: [
          {
            current: snapshot({
              buffered: [[0, BUFFER_HIGH]],
              time: RESUME_AT,
            }),
            type: "timeupdate",
          },
        ],
        expected: {
          control: {
            request: { frontier: BUFFER_HIGH, position: BUFFER_HIGH },
            type: "request",
          },
          persist: RESUME_AT,
        },
      },
    ],
  },
  {
    name: "an external unbuffered seek retargets acquisition",
    steps: [
      source_opened(),
      {
        action: [{ current: snapshot(), type: "seeked" }],
        expected: {},
      },
      {
        action: [
          {
            current: snapshot({ seeking: true, time: 110 }),
            type: "seeking",
          },
        ],
        expected: {
          control: {
            request: { frontier: 110, position: 110 },
            type: "request",
          },
          persist: 110,
        },
      },
    ],
  },
  {
    name: "a failed request reports and retries from its frontier",
    steps: [
      source_opened(),
      {
        action: [{ error: failure, type: "request_failed" }],
        expected: { error: failure },
      },
      {
        action: [{ type: "request_retry", current: snapshot() }],
        expected: {
          control: {
            request: { frontier: 0, position: 0 },
            type: "request",
          },
        },
      },
    ],
  },
  {
    name: "a batch folds independent effects",
    steps: [
      source_opened(),
      {
        action: [{ current: snapshot(), type: "seeked" }],
        expected: {},
      },
      {
        action: [{ type: "request_failed", error: failure }],
        expected: { error: failure },
      },
      {
        action: [
          {
            current: snapshot({ buffered: [[0, 20]], time: 10 }),
            type: "request_retry",
          },
          {
            current: snapshot({ buffered: [[0, 20]], time: 10 }),
            type: "timeupdate",
          },
          {
            current: snapshot({ buffered: [[0, 20]], time: 10 }),
            type: "progress",
          },
        ],
        expected: {
          control: {
            request: { frontier: 20, position: 20 },
            type: "request",
          },
          persist: 10,
        },
      },
    ],
  },
]

await run_cases([
  {
    name: "a rounded clock before the first frame only needs one corrective seek",
    run: async (): Promise<void> => {
      const dispatch = playback_transitions(0)
      dispatch([{ type: "source_closed", position: 10, paused: false }])
      dispatch([{ type: "source_opened" }])
      const current = snapshot({ time: 10, buffered: [[10.05, 30]] })
      equal(dispatch([{ type: "waiting", current }]).seek, 10.05)
      for (const type of ["seeking", "waiting", "buffered"] as const) {
        equal(
          dispatch([{ type, current: { ...current, seeking: true } }]).seek,
          undefined,
        )
      }
      deepEqual(dispatch([{ type: "seeked", current }]), { play: true })
      equal(dispatch([{ type: "timeupdate", current }]).seek, undefined)
      dispatch([{ type: "timeupdate", current: { ...current, time: 18 } }])
      equal(dispatch([{ type: "seeking", current }]).seek, 10.05)
    },
  },
  ...(
    [
      ["play", "canplay"],
      ["canplay", "play"],
    ] as const
  ).map((types) => ({
    name: `native play owns resumption for ${types.join("/")}`,
    run: async (): Promise<void> => {
      const dispatch = playback_transitions(0)
      dispatch([{ type: "source_opened" }])
      dispatch([{ type: "source_closed", paused: false, position: 0 }])
      dispatch([{ type: "source_opened" }])
      const effects = dispatch(
        types.map((type) => ({ type, current: snapshot() })),
      )
      equal(effects.play, false)
      equal(
        dispatch([{ type: "canplay", current: snapshot() }]).play,
        undefined,
      )
    },
  })),
  ...[false, true].flatMap((paused) =>
    (
      [
        ["error", "timeupdate"],
        ["timeupdate", "error"],
      ] as const
    ).map((types) => ({
      name: `rebuild defers play for ${types.join("/")} with paused=${paused}`,
      run: async (): Promise<void> => {
        const dispatch = playback_transitions(0)
        dispatch([{ type: "source_opened" }])
        dispatch([{ type: "source_closed", position: 0, paused }])
        dispatch([{ type: "source_opened" }])
        const current = snapshot({
          paused,
          error: { code: 3, message: "decode failed" } as MediaError,
        })
        const effects = dispatch(types.map((type) => ({ type, current })))
        deepEqual(effects.control, { type: "rebuild" })
        equal(effects.play, undefined)
        dispatch([{ type: "source_opened" }])
        equal(
          dispatch([{ type: "canplay", current: snapshot() }]).play,
          paused ? undefined : true,
        )
        equal(
          dispatch([{ type: "canplay", current: snapshot() }]).play,
          undefined,
        )
      },
    })),
  ),
  ...cases.map(({ name, position = 0, steps }) => ({
    name,
    run: async (): Promise<void> => {
      const dispatch = playback_transitions(position)

      for (const [index, { action, expected }] of steps.entries()) {
        deepEqual(
          dispatch(action),
          expected,
          `step ${index + 1}: ${JSON.stringify(action)}`,
        )
      }
    },
  })),
  ...([[], [[20, 40]]] as const).map((buffered) => ({
    name: `quota with no playable future in ${JSON.stringify(buffered)} requests a retry`,
    run: async (): Promise<void> => {
      const dispatch = playback_transitions(40)
      dispatch([{ type: "source_opened" }])
      const effects = dispatch([
        {
          type: "buffer_full",
          playable: true,
          current: snapshot({
            buffered,
            time: 40,
          }),
        },
      ])
      equal(effects.error, undefined)
      deepEqual(effects.control, { type: "retry" })
      equal(effects.buffer, undefined)
    },
  })),
  ...[2, 3].map((ready): { name: string; run: () => Promise<void> } => ({
    name: `quota with a short buffered tail at readiness ${ready} ${ready >= 3 ? "waits for playback" : "rebuilds instead of waiting for an immobile clock"}`,
    run: async (): Promise<void> => {
      const dispatch = playback_transitions(1531.375)
      dispatch([{ type: "source_opened" }])
      const effects = dispatch([
        {
          type: "buffer_full",
          playable: ready >= 3,
          current: snapshot({
            time: 1535.324599,
            duration: 5000,
            paused: false,
            buffered: [
              [1531.375, 1535.398274],
              [4974, 4981],
            ],
          }),
        },
      ])
      deepEqual(effects, { control: { type: ready >= 3 ? "pause" : "retry" } })
    },
  })),
])
