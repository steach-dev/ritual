// Every diagram in the docs. `text` is what readers of the Markdown copy and screen readers get.

/** you: a person decides. model: an agent. code: Ritual's own program. warn: a gate that only warns. */
export type Kind = 'you' | 'model' | 'code' | 'warn';
export type Node = { title: string; detail?: string; kind: Kind; x: number; y: number; w?: number; h?: number };
export type Edge = { d: string; dashed?: boolean };
export type Note = { text: string; x: number; y: number; heading?: boolean };
export type Diagram = {
  height: number;
  text: string;
  nodes: Node[];
  edges: Edge[];
  notes?: Note[];
  dividers?: string;
};

const lifecycle: Diagram = {
  height: 400,
  text: 'You agree the contract. Agents make the change. Ritual checks it with the gates and writes the bundle, and you review it. A failed gate sends the change back to the agents.',
  dividers: 'M180 0V400M360 0V400',
  notes: [
    { text: 'You decide', x: 90, y: 16, heading: true },
    { text: 'An agent decides', x: 270, y: 16, heading: true },
    { text: 'Ritual decides', x: 450, y: 16, heading: true },
    { text: 'fail: repair', x: 315, y: 232 },
  ],
  nodes: [
    { title: 'Contract', detail: 'what it must do', kind: 'you', x: 90, y: 36 },
    { title: 'Agents run', detail: 'plan, write, review', kind: 'model', x: 270, y: 112 },
    { title: 'Gates', detail: 'pass, fail or stop', kind: 'code', x: 450, y: 188 },
    { title: 'Bundle', detail: 'the evidence', kind: 'code', x: 450, y: 264 },
    { title: 'Review', detail: 'merge or send back', kind: 'you', x: 90, y: 340 },
  ],
  edges: [
    { d: 'M170 62H270V110' },
    { d: 'M350 138H450V186' },
    { d: 'M450 240V262' },
    { d: 'M370 290H90V338' },
    { d: 'M370 214H270V166', dashed: true },
  ],
};

const runLoop: Diagram = {
  height: 236,
  text: 'Plan, implement, gates, review, commit. A failed gate or a blocking review finding goes to repair, and back through the gates.',
  nodes: [
    { title: 'Plan', detail: 'agent', kind: 'model', x: 90, y: 20 },
    { title: 'Implement', detail: 'agent', kind: 'model', x: 270, y: 20 },
    { title: 'Gates', detail: 'code', kind: 'code', x: 450, y: 20 },
    { title: 'Commit', detail: 'code', kind: 'code', x: 90, y: 130 },
    { title: 'Review', detail: 'agent', kind: 'model', x: 270, y: 130 },
    { title: 'Repair', detail: 'agent', kind: 'model', x: 450, y: 130 },
  ],
  edges: [
    { d: 'M170 46H188' },
    { d: 'M350 46H368' },
    { d: 'M400 72V100H270V128' },
    { d: 'M480 72V128', dashed: true },
    { d: 'M430 130V74', dashed: true },
    { d: 'M270 182V206H450V184', dashed: true },
    { d: 'M190 156H172' },
  ],
  notes: [
    { text: 'pass', x: 335, y: 94 },
    { text: 'fail', x: 498, y: 105 },
    { text: 'blocking finding', x: 360, y: 224 },
  ],
};

// One row per question the gates answer. The G number gives the running order.
const groups: [string, [string, number, boolean?][]][] = [
  ['Does the change stay in bounds?', [['guard', 0], ['codegen', 1]]],
  ['Tidy it (only warns)', [['format', 2, true], ['fix', 3, true]]],
  ['Is the code healthy?', [['analyze', 4], ['layers', 5]]],
  ['Does it work?', [['tests', 6], ['contract', 7], ['sweep', 8], ['probes', 9], ['live', 12]]],
  ['Advice for a person (only warns)', [['reuse', 10, true], ['style', 11, true]]],
];
const box = { w: 100, h: 40, gap: 8, row: 76 };
const gates: Diagram = {
  height: box.row * groups.length,
  text: `Thirteen gates, grouped by the question they answer. ${groups
    .map(([question, row]) => `${question} ${row.map(([name, number]) => `G${number} ${name}`).join(', ')}.`)
    .join(' ')} The gates that only warn never stop a change.`,
  notes: groups.map(([question], index) => ({ text: question, x: 270, y: 16 + box.row * index, heading: true })),
  nodes: groups.flatMap(([, row], index) => {
    const left = (540 - row.length * box.w - (row.length - 1) * box.gap) / 2;
    return row.map(([title, number, warns], position): Node => ({
      title,
      detail: `G${number}`,
      kind: warns ? 'warn' : 'code',
      x: left + box.w / 2 + position * (box.w + box.gap),
      y: 26 + box.row * index,
      w: box.w,
      h: box.h,
    }));
  }),
  edges: [],
};

const contextPack: Diagram = {
  height: 256,
  text: 'Ritual builds a context pack from your project, in priority order: goal, rules, related files, their APIs, symbols to reuse. It is trimmed from the bottom, and given with any matching skills to a fresh agent session.',
  nodes: [
    { title: 'Your project', detail: 'index, rules, goal', kind: 'code', x: 80, y: 90, w: 140 },
    ...['1. goal', '2. rules', '3. related files', '4. their APIs', '5. reuse'].map(
      (title, index): Node => ({ title, kind: 'code', x: 270, y: 8 + 44 * index, w: 150, h: 36 }),
    ),
    { title: 'Agent step', detail: 'fresh session', kind: 'model', x: 460, y: 90, w: 140 },
    { title: 'Skills', detail: 'if they apply', kind: 'code', x: 460, y: 178, w: 140 },
  ],
  edges: [{ d: 'M150 116H193' }, { d: 'M345 116H388' }, { d: 'M460 178V144' }],
  notes: [{ text: 'trimmed from the bottom to fit the budget', x: 270, y: 244 }],
};

const stopHook: Diagram = {
  height: 190,
  text: 'When the agent finishes a turn that changed Dart files, the gates run. If they pass, the agent is done. If they block, the agent gets the report and repairs once; if they still block, you are told.',
  nodes: [
    { title: 'Agent finishes', detail: 'Dart files changed', kind: 'model', x: 90, y: 20 },
    { title: 'Gates', detail: 'run by the hook', kind: 'code', x: 270, y: 20 },
    { title: 'Done', detail: 'nothing blocks', kind: 'code', x: 450, y: 20 },
    { title: 'Agent repairs', detail: 'gets the report, once', kind: 'model', x: 270, y: 130 },
    { title: 'You are told', detail: 'if still blocked', kind: 'you', x: 450, y: 130 },
  ],
  edges: [
    { d: 'M170 46H188' },
    { d: 'M350 46H368' },
    { d: 'M240 72V128', dashed: true },
    { d: 'M300 130V74', dashed: true },
    { d: 'M350 156H368' },
  ],
  notes: [
    { text: 'blocked', x: 212, y: 105 },
    { text: 'recheck', x: 328, y: 105 },
  ],
};

export const diagrams = { lifecycle, runLoop, gates, contextPack, stopHook };
