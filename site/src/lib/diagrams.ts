// Every diagram in the docs. `text` is what readers of the Markdown copy and screen readers get.

/** you: a person decides. model: an agent. code: Ritual. */
export type Kind = 'you' | 'model' | 'code';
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
  text: 'You agree the contract, agents run it, code gates the change and writes the bundle, and you review it. A failed gate sends the change back to the agents.',
  dividers: 'M180 0V400M360 0V400',
  notes: [
    { text: 'You decide', x: 90, y: 16, heading: true },
    { text: 'Model decides', x: 270, y: 16, heading: true },
    { text: 'Code decides', x: 450, y: 16, heading: true },
    { text: 'fail: repair', x: 315, y: 232 },
  ],
  nodes: [
    { title: 'Contract', detail: 'what done means', kind: 'you', x: 90, y: 36 },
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

// Four to a row, in running order. Gates that only warn are drawn like agent steps: dashed.
const names = ['guard', 'codegen', 'format', 'fix', 'analyze', 'layers', 'tests', 'contract', 'sweep', 'probes', 'reuse', 'style', 'live'];
const warnOnly = ['format', 'fix', 'reuse', 'style'];
const column = [65, 202, 339, 476];
const gates: Diagram = {
  height: 290,
  text: `Gates run in order: ${names.map((name, index) => `G${index} ${name}`).join(', ')}. ${warnOnly.join(', ')} only warn; the others block.`,
  nodes: names.map((title, index) => ({
    title,
    detail: `G${index}`,
    kind: warnOnly.includes(title) ? 'model' : 'code',
    x: column[index % 4],
    y: 8 + 72 * Math.floor(index / 4),
    w: 112,
    h: 46,
  })),
  edges: names.slice(1).map((_, index) => {
    const y = 8 + 72 * Math.floor(index / 4);
    return index % 4 === 3
      ? { d: `M476 ${y + 46}V${y + 59}H65V${y + 70}` }
      : { d: `M${column[index % 4] + 56} ${y + 23}H${column[(index % 4) + 1] - 58}` };
  }),
  notes: [{ text: 'solid: blocks · dashed: warns only', x: 330, y: 250 }],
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

const claudeHook: Diagram = {
  height: 190,
  text: 'When Claude finishes a turn that changed Dart files, the gates run. If they pass, Claude is done. If they block, Claude gets the report and repairs once; if they still block, you are told.',
  nodes: [
    { title: 'Claude finishes', detail: 'Dart files changed', kind: 'model', x: 90, y: 20 },
    { title: 'Gates', detail: 'run by the hook', kind: 'code', x: 270, y: 20 },
    { title: 'Done', detail: 'nothing blocks', kind: 'code', x: 450, y: 20 },
    { title: 'Claude repairs', detail: 'gets the report, once', kind: 'model', x: 270, y: 130 },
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

export const diagrams = { lifecycle, runLoop, gates, contextPack, claudeHook };
