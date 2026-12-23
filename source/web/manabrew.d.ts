/** A deck card Parun can't play. */
export interface DeckIssue {
  playerIndex: number;
  playerName: string;
  section: string;
  cardName: string;
  error: string;
}

/** What a match is set up from. Parun plays two players, each dealt seven cards. */
export interface MatchConfig {
  protocolVersion?: number;
  playerNames: string[];
  /** The rules' own: 20, 25 in Brawl, 40 with a commander. */
  startingLife: number;
  /** One seed plays the same game in every browser. */
  seed: number;
  format?: string | null;
  /** The protocol's `Deck`s, one a player. */
  decks: unknown[];
  commanderNames?: Array<string | null>;
  openingHandSize?: number;
}

/** The protocol's `GameViewDto`, `Prompt` and `ProtocolError`. */
export interface ViewResult {
  protocolVersion: number;
  state: { gameView: unknown };
  /** Only the viewer's own. */
  prompt?: unknown;
  /** Why a response or directive was refused; the open prompt stands. */
  error?: unknown;
}

/** Every method throws an `Error` where play can't go on. */
export class Game {
  private constructor();
  manabrewProtocolVersion(): number;
  registerManabrewDeckSources(decks: unknown[]): { failed: DeckIssue[] };
  validateManabrewMatchConfig(config: MatchConfig): { valid: boolean; issues: DeckIssue[] };
  startManabrewMatch(config: MatchConfig): ViewResult;
  /** The game as a player sees it, or as a spectator does. */
  manabrewView(viewer?: number | null): ViewResult;
  manabrewPublicState(): { gameView: unknown };
  manabrewRespond(player: number, promptId: number, output: unknown): ViewResult;
  manabrewApplyDirective(player: number, directive: unknown): ViewResult;
}

export default function load(options?: {
  wasm?: string | URL;
  data?: string | URL;
  get?: (url: string | URL) => Promise<Response>;
}): Promise<Game>;
