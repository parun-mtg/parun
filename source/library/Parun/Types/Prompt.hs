{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

module Parun.Types.Prompt where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BallotChoice as BallotChoice
import qualified Parun.Types.BuybackDecision as BuybackDecision
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CheckAnswer as CheckAnswer
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDamageOption as CombatDamageOption
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Concession as Concession
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntwineDecision as EntwineDecision
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForageMode as ForageMode
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.GuessAnswer as GuessAnswer
import qualified Parun.Types.HandActionIndex as HandActionIndex
import qualified Parun.Types.HybridPayment as HybridPayment
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.KickerDecision as KickerDecision
import qualified Parun.Types.LandOrNonland as LandOrNonland
import qualified Parun.Types.LearnMode as LearnMode
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.MulliganOffer as MulliganOffer
import qualified Parun.Types.MutateSide as MutateSide
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.NumberFloor as NumberFloor
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OpponentPurpose as OpponentPurpose
import qualified Parun.Types.OptionalCostSource as OptionalCostSource
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.Parity as Parity
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PayerAnswer as PayerAnswer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PhyrexianPayment as PhyrexianPayment
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.RerolledDie as RerolledDie
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SearchPlace as SearchPlace
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StatedEffect as StatedEffect
import qualified Parun.Types.StickerRef as StickerRef
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TallyShare as TallyShare
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.TimeTravelChoice as TimeTravelChoice
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.WordFamily as WordFamily
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- | A question the engine puts to a player. The resolution-time choices share
-- one posture: choose, not target (CR 115.1); filter the candidates rather than
-- trusting the answer; raise the prompt only where two or more candidates make
-- it a real choice, unless a "may" or an "any number" makes one candidate a
-- real fork.
--
-- Randomness is no choice, so a prompt that draws or looks something up carries
-- neither Decider nor PlayerId.
data Prompt r where
  ChooseAction :: Decider.Decider -> PlayerId.PlayerId -> [Action.Action] -> Prompt Action.Action
  -- | CR 104.3a. No Decider: CR 724.6 needs the ask to reach the true player.
  Concede :: PlayerId.PlayerId -> Prompt Concession.Concession
  -- | CR 807.5b: which turn marker's stack, by number, a player with priority for each acts on.
  ChooseTurnMarker :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | CR 733.2a: which pass, newest first, to repeat and how often; Nothing takes it back.
  ProposeShortcut :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ShortcutPass.ShortcutPass -> Prompt (Maybe ShortcutRepeat.ShortcutRepeat)
  -- | CR 733.2b: accept a proposed shortcut (Nothing), or stop it at one of these points.
  ReviewShortcut :: Decider.Decider -> PlayerId.PlayerId -> ShortcutProposal.ShortcutProposal -> [ShortcutPoint.ShortcutPoint] -> Prompt (Maybe ShortcutPoint.ShortcutPoint)
  Shuffle :: [ObjectId.ObjectId] -> Prompt [ObjectId.ObjectId]
  -- | CR 730.2 \/ 103.1c: a starting player drawn at random; the turn order is rotated to them.
  RandomFirstPlayer :: NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | Which object randomness named.
  RandomObject :: NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 103.2d: which of these sheet positions randomness draws next.
  RandomStickerSheet :: NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | Which card name randomness drew; a name, since no object exists yet.
  RandomCard :: NonEmpty.NonEmpty CardName.CardName -> Prompt CardName.CardName
  -- | Which card its controller CHOSE out of a printed spellbook (Parun.Types.Conjure).
  ChooseConjuredCard :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty CardName.CardName -> Prompt CardName.CardName
  -- | Which number randomness named from the first Natural to the second, each equally likely.
  RandomNumber :: Natural.Natural -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 806.3 / 807.3: which player randomness named out of the offered set.
  RandomPlayer :: NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | Which target randomness named for a slot filled at random, one draw per target.
  --
  -- Over players and objects alike, so that an "any target" draw is uniform
  -- over both kinds.
  RandomTarget :: NonEmpty.NonEmpty Recipient.Recipient -> Prompt Recipient.Recipient
  -- | CR 608.2d: which branch of a group randomness drew, by its ordinal, one draw per branch run.
  RandomClause :: NonEmpty.NonEmpty ClauseIndex.ClauseIndex -> Prompt ClauseIndex.ClauseIndex
  -- | CR 706.1a: what an N-sided die came up, CR 706.2's natural result before any modifier.
  RollDie :: Natural.Natural -> Prompt Natural.Natural
  -- | CR 108.1 / 201.4: which card in the Oracle card reference a name belongs to, if any.
  --
  -- Asked of the interpreter, since the engine holds no reference.
  LookUpCard :: CardName.CardName -> Prompt (Maybe Card.Card)
  -- | CR 108.1: the names of the Oracle reference's cards the filter admits, one to be picked.
  --
  -- The Integer is the bound Filter.Measures' EnclosingAmount reads. The Texts are
  -- the set code one of the card's printings is in and the pool the card is legal
  -- in, if the pick names one, which the engine takes on trust: neither is in the
  -- game state.
  ReferenceCards :: Filter.Filter Keyword.Keyword -> Maybe Integer -> Maybe Text.Text -> Maybe Text.Text -> Prompt [CardName.CardName]
  -- | CR 108.1: every name the filter admits in the Oracle reference, judged as printed.
  --
  -- Asked once per filter a live Modification.AddNamesMatching carries
  -- (CR 612.7), since the projection that reads the answer cannot ask, and by a
  -- random card name (CR 201.4).
  ReferenceNames :: NameReading.NameReading -> Filter.Filter Keyword.Keyword -> Prompt [CardName.CardName]
  -- | Every watermark, set or artist in the reference's printing table, each by the word it is chosen by.
  ReferencePrinted :: PrintedQuality.PrintedQuality -> Prompt (Map.Map Text.Text Text.Text)
  -- | CR 706.4: which of a roll's results the roller uses, an index in roll order.
  --
  -- Or, by the Bool, which die is ignored (CR 706.6).
  --
  -- Each result is its number, the player who threw it, the events the die
  -- carries (a planar die's tells its face, CR 901.3a), and the place of each
  -- reroll it carries among the roll's, counted from 1 in the order made, which
  -- tells apart results reading the same number.
  ChooseDieResult :: Decider.Decider -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Bool -> NonEmpty.NonEmpty (Natural.Natural, PlayerId.PlayerId, [GameEvent.GameEvent], [Natural.Natural]) -> Prompt Natural.Natural
  -- | CR 706.8b: how many of each stored result the object has to reroll, clamped to what it has.
  ChooseStoredRerolls :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map StoredResult.StoredResult Natural.Natural -> Prompt (Map.Map StoredResult.StoredResult Natural.Natural)
  -- | CR 706.2b / 705.1: whether an offered reroll of a die, or reflip of a coin, is taken.
  --
  -- The seat is the MODIFIER's "you" (CR 109.5) and not always the roller.
  --
  -- The ThrowResults are every die or coin thrown at once, in order, the
  -- NATURAL result each shows now, beside what it was thrown for; the Natural
  -- indexes the one offered. What other players threw at once is in
  -- Parun.Types.Scratch.thrownBeside.
  --
  -- The Cost is CR 706.2a's "associated cost", or that of an ability activated
  -- inside the roll. Raised only once the payer can afford it.
  Rethrow :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, ThrowResult.ThrowResult) -> Natural.Natural -> Maybe (Cost.Cost Keyword.Keyword) -> Prompt OptionalDecision.OptionalDecision
  -- | CR 706.2b: which natural results, by index in roll order, one cost rerolls; empty declines.
  RerollDice :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ThrowResult.ThrowResult -> Maybe (Cost.Cost Keyword.Keyword) -> Prompt (Set.Set Natural.Natural)
  -- | CR 706.2b: on which die, by index, and which way a modifier is taken; Nothing declines.
  --
  -- The lone Natural is the amount, before the ways offered. The Integers are
  -- unclamped, CR 706.2 clamping nothing before the last modifier; no amount
  -- moves the planar die's face (CR 901.9d).
  AdjustDieRoll :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Either PlanarDieFace.PlanarDieFace Integer) -> Natural.Natural -> NonEmpty.NonEmpty RollAdjustment.RollAdjustment -> Maybe (Cost.Cost Keyword.Keyword) -> Prompt (Maybe (Natural.Natural, RollAdjustment.RollAdjustment))
  -- | CR 706.2: on which die, by index, a number is put in place of the result, and which, by index.
  --
  -- Nothing declines. The object is the one stating the swap; each number is
  -- its base power or toughness, which takes the result in exchange
  -- (CR 701.12g), or a result stored on it (CR 706.8a).
  SwapDieRoll :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Integer -> NonEmpty.NonEmpty (Maybe Measure.Measure, Integer) -> Prompt (Maybe (Natural.Natural, Natural.Natural))
  -- | CR 706.2b: which competing modifier the roller applies next, an index into the candidates.
  --
  -- Each is the object stating it and the die it reaches, by its place in the
  -- roll and its natural result (Nothing: the whole roll). Re-asked after each
  -- one applies or is declined.
  ChooseRollModifier :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe ObjectId.ObjectId, Maybe (Natural.Natural, ThrowResult.ThrowResult)) -> Prompt Natural.Natural
  -- | CR 705.1: which face a flipped coin came up, asked after CallCoin (CR 705.2).
  FlipCoin :: Prompt CoinFace.CoinFace
  -- | CR 705.2: the face the flipping player calls; a face-only flip asks no call.
  CallCoin :: Decider.Decider -> PlayerId.PlayerId -> Prompt CoinFace.CoinFace
  -- | CR 705.1 / 614.1a: which DISTINCT face the flipper keeps when one flip took several coins.
  --
  -- Then every flip the flipper made at once (CR 608.2f), each as what it was
  -- made for and its coins' faces, and the place of the one being decided.
  -- Another player's are in Parun.Types.Scratch.thrownBeside.
  ChooseCoinResult :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty CoinFace.CoinFace -> [(Maybe Recipient.Recipient, [CoinFace.CoinFace])] -> Natural.Natural -> Prompt CoinFace.CoinFace
  -- | CR 514.1 / 701.9b: which cards of the hand to discard, the Natural how many.
  --
  -- The Seq is what the players before this one chose (CR 101.4b).
  ChooseDiscard :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt [ObjectId.ObjectId]
  -- | CR 701.22a: the library's top cards, top-first; answers (bottom, top), each inward.
  ChooseScry :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt ([ObjectId.ObjectId], [ObjectId.ObjectId])
  -- | CR 701.25a: as ChooseScry, the first list going to the graveyard in order (CR 404.3).
  ChooseSurveil :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt ([ObjectId.ObjectId], [ObjectId.ObjectId])
  -- | CR 701.29a: as ChooseScry; first the fatesealer's PlayerId, then the library's owner's.
  ChooseFateseal :: Decider.Decider -> PlayerId.PlayerId -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt ([ObjectId.ObjectId], [ObjectId.ObjectId])
  -- | CR 701.44a: whether the explorer (first ObjectId) bins the revealed nonland card (second).
  ChooseExplore :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 507.1 / 703.4h: which opponent is the defending player (CR 506.2).
  ChooseDefender :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | CR 601.2g / 602.2b: which mana source to activate next, the pool not covering the cost.
  --
  -- Nothing declines (CR 118.3c). Never elided; the list holds one source per
  -- interchangeability class (Parun.Engine.Interchangeable).
  --
  -- The ManaCost is the cost being paid, before the pool is spent on it. The
  -- last ObjectId is the spell or ability a decline leaves unpaid and so
  -- reversed (CR 734.1); Nothing where the payment is not its own, or a
  -- substitute, an assisting player or life could still pay (CR 702.51b,
  -- 702.132a).
  ChooseManaSource :: Decider.Decider -> PlayerId.PlayerId -> ManaCost.ManaCost -> NonEmpty.NonEmpty ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 605.3a: which further source to activate once the pool covers the cost, or Nothing to pay.
  --
  -- Never elided, since floating mana is observable.
  ChooseExtraManaSource :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 734.1: whether one mana ability of a reversed action is reversed too, newest first.
  ReverseManaAbilities :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 116.2c / 605.3a: whether to pay this much life for one mana of this type, never elided.
  --
  -- Channel is no mana ability, so it is no ChooseManaSource candidate.
  PayLifeForMana :: Decider.Decider -> PlayerId.PlayerId -> Natural.Natural -> ManaType.ManaType -> Prompt OptionalDecision.OptionalDecision
  -- | CR 605.3b: which mana the source produces, as the mana ability resolves.
  ChooseManaYield :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaOption.ManaOption -> Prompt ManaOption.ManaOption
  -- | CR 601.2h: which pool unit pays one symbol, elided if every way leaves the same pool.
  ChooseManaToSpend :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ManaUnit.ManaUnit -> Prompt ManaUnit.ManaUnit
  -- | CR 601.2h: which of the spent mana paid the object's X, asked only if the object reads that.
  ChooseManaSpentOnX :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Mana.Mana -> Prompt Mana.Mana
  -- | CR 701.34a: which permanents and players with a counter get one more of each kind.
  ChooseProliferate :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> Prompt (Set.Set ObjectId.ObjectId, Set.Set PlayerId.PlayerId)
  -- | CR 119.7-8: each chosen player mapped to the one whose previous life total they take.
  --
  -- A permutation naming at most one member of each team sharing a life total
  -- (CR 810.9f), which Parun.Engine.Resolve checks.
  ChooseRedistribution :: Decider.Decider -> PlayerId.PlayerId -> [(PlayerId.PlayerId, Integer)] -> Prompt (Map.Map PlayerId.PlayerId PlayerId.PlayerId)
  -- | CR 701.54a: which creature becomes the tempted player's Ring-bearer.
  ChooseRingBearer :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.39a: which creature tied for least toughness is bolstered by the resolving object.
  ChooseBolster :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.47a / 701.71a: which Army or Jace token gets the counters, once the rule's is created.
  ChooseAmass :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.68a: which creature is blighted.
  ChooseBlight :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.4a: which object is beheld next, a card in hand or a permanent, asked once per object.
  --
  -- The lone ObjectId is the object the cost is on.
  ChooseBehold :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.38a / 701.38b: which of the listed choices this player votes for, asked in turn order.
  --
  -- The Decider may be a player an effect has choose for them. The Bool offers
  -- casting no ballot (Nothing), Parun.Types.Vote.upToOne.
  ChooseVote :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (BallotChoice.BallotChoice ObjectId.ObjectId) -> Bool -> Prompt (Maybe (BallotChoice.BallotChoice ObjectId.ObjectId))
  -- | Which of these counter kinds, the CounterKindFor saying what for and whose.
  ChooseCounterKind :: Decider.Decider -> PlayerId.PlayerId -> CounterKindFor.CounterKindFor k -> NonEmpty.NonEmpty k -> Prompt k
  -- | CR 122.5: how many counters of each kind move off the first object onto the second.
  ChooseMovedCounters :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Prompt (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  -- | CR 122.5: ChooseMovedCounters for "one or more"; empty is repaired to one of the first.
  ChooseMovedCountersAtLeastOne :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Prompt (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  -- | CR 122.5: how many counters of each kind a move puts onto each of several destinations.
  --
  -- The sum comes off the first object, the tallies clamped in offered order.
  ChooseDistributedMovedCounters :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> MoveSpread.MoveSpread -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  -- | CR 122.5 / 608.2d: ChooseCounterKind with declining, for the second object (off the first).
  --
  -- An unoffered kind reads as declining.
  ChooseCounterOrNone :: Decider.Decider -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (CounterKind.CounterKind Keyword.Keyword) -> Prompt (Maybe (CounterKind.CounterKind Keyword.Keyword))
  -- | CR 107.14 / 118.3: how much {E} the player pays, at most the Natural; zero declines.
  ChoosePaidEnergy :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 107.1c / 608.2d: a number chosen as something resolves.
  --
  -- The Natural is its floor, the NumberFloor what that floor means, the Maybe
  -- its bound, to which the answer is clamped, and the Set the numbers between
  -- them not on offer.
  ChooseNumber :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> NumberFloor.NumberFloor -> Maybe Natural.Natural -> Set.Set Natural.Natural -> Prompt Natural.Natural
  -- | CR 702.155b / 715.3b: which chapter a Saga enters on, up to the final one (CR 715.2d).
  ChooseReadAheadChapter :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 609.7a: which source of damage a prevention or redirection effect applies to.
  ChooseDamageSource :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 603.7b: which of several simultaneous events triggers a one-shot delayed trigger.
  --
  -- Indexed in log order, since the events may compare equal.
  ChooseDelayedTriggerEvent :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty GameEvent.GameEvent -> Prompt Natural.Natural
  -- | CR 608.2d: which "until end of turn" or "this turn" effect is kept, by index.
  ChooseTurnEffect :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty StatedEffect.StatedEffect -> Prompt Natural.Natural
  -- | CR 608.2d: which of a permanent's triggered abilities an effect has trigger, by index.
  ChooseTriggeredAbility :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty TriggerEntry.TriggerEntry -> Prompt Natural.Natural
  -- | CR 608.2d: which of a permanent's activated abilities an effect has activated, by index.
  --
  -- The second ObjectId is the permanent, the first the resolving object's source.
  ChooseActivatedAbility :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)) -> Prompt Natural.Natural
  -- | CR 608.2d: which graveyard card is taken, the PlayerId being the chooser, not the owner.
  --
  -- ONE of these per card an exact count names, in APNAP order (CR 101.4). The
  -- Seq is every card already taken, beside who took it (CR 101.4b).
  ChooseCardInGraveyard :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, ObjectId.ObjectId) -> Prompt ObjectId.ObjectId
  -- | CR 608.2d: which card of their own hand is taken, asked once per card.
  --
  -- The lone ObjectId is the resolving object, or the one whose CR 118.12 or
  -- CR 601.2h cost is being paid.
  ChooseCardInHand :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 608.2d: which one card of a group, the lone ObjectId being the object choosing.
  ChooseCardFromAmong :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 309.2a \/ 701.49a: which dungeon a venturing player brings in, no object yet (CR 400.11).
  ChooseDungeon :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PrintingId.PrintingId -> Prompt PrintingId.PrintingId
  -- | CR 123.3: which available sticker the placer puts on this object.
  ChooseSticker :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty StickerRef.StickerRef -> Prompt StickerRef.StickerRef
  -- | CR 702.33h: ChooseSticker with declining added; an unoffered sticker reads as declining.
  ChooseStickerOrNone :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty StickerRef.StickerRef -> Prompt (Maybe StickerRef.StickerRef)
  -- | CR 123.6b: after how many words of this object's name a name sticker's word goes.
  ChooseNamePosition :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | Augment: which of a combined host's "When this creature enters" abilities, first to last from 1, goes.
  ChooseHostAbility :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | CR 103.2b \/ 702.139a: which card, if any, a player reveals as their companion.
  --
  -- An OutsideCard because in a subgame a main-game object is outside the game
  -- too (CR 730.4), and which copy is revealed decides what CR 116.2g later
  -- takes out of the main game (CR 730.4a).
  ChooseCompanion :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty OutsideCard.OutsideCard -> Prompt (Maybe OutsideCard.OutsideCard)
  -- | CR 400.11c \/ 730.4: which cards from outside the game, between the two Naturals.
  --
  -- Each is offered beside how many copies there are, which the answer may name
  -- once each. An OutsideCard because which zone it leaves decides what
  -- triggers (CR 730.4a).
  ChooseFromOutsideTheGame :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (OutsideCard.OutsideCard, Natural.Natural) -> Natural.Natural -> Natural.Natural -> Prompt [OutsideCard.OutsideCard]
  -- | CR 309.5a \/ 701.49b: which room of this dungeon card a venturing player moves into.
  ChooseRoom :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty RoomIndex.RoomIndex -> Prompt RoomIndex.RoomIndex
  -- | CR 709.5f \/ 709.5g: which half of a permanent is locked or unlocked, or copied, by name (CR 709.4a).
  ChooseHalf :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty CardName.CardName -> Prompt CardName.CardName
  -- | CR 704.5j: which same-named legendary permanent its controller keeps, one prompt per name.
  --
  -- Or, given the permanent that limits them to one, which commander a player
  -- keeps in the command zone (Spice Rack).
  --
  -- Never elided. The Seq is what the same check's earlier questions were
  -- answered (CR 101.4b).
  ChooseLegend :: Decider.Decider -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Prompt ObjectId.ObjectId
  -- | CR 508.1a: which of the legal attackers attack; ChooseAttackTarget asks what (CR 508.1b).
  DeclareAttackers :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [ObjectId.ObjectId]
  -- | CR 508.1b: what one attacking creature attacks, entering attacking included (CR 508.4).
  ChooseAttackTarget :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty AttackTarget.AttackTarget -> Prompt AttackTarget.AttackTarget
  -- | CR 508.1e / 702.22c: which attackers band together, each beside what it attacks (CR 508.1b).
  DeclareBands :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)] -> Prompt [Set.Set ObjectId.ObjectId]
  -- | CR 508.1g / 701.43d: whether an attacker is exerted by one paragraph, by Exert.linked.
  --
  -- Never elided: CR 701.43b makes an exerted creature exertable again.
  ChooseExert :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> Prompt OptionalDecision.OptionalDecision
  -- | CR 508.1g / 702.154a: which creature, if any, one chosen attacker with enlist taps.
  --
  -- An answer outside the candidates is rejected rather than repaired.
  ChooseEnlist :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 706.2b: which other die or coin a nested "reroll any die" throws again; Nothing, the one under way.
  --
  -- What the throws further out show is in Parun.Types.Scratch.throwing.
  ChooseRerolledDie :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty RerolledDie.RerolledDie -> Prompt (Maybe RerolledDie.RerolledDie)
  -- | CR 702.99a: the creature, if any, a resolving spell with cipher is exiled encoded on.
  ChooseEncode :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 509.1: the legal blockers, each with what it may block (CR 509.1b), then the attackers.
  --
  -- The answer maps each blocking creature to the set it blocks, a non-blocker
  -- absent.
  DeclareBlockers :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> [ObjectId.ObjectId] -> Prompt (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
  -- | CR 700.3: the defending player's creatures divided into this many piles (CR 700.3d).
  DividePiles :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt [Set.Set ObjectId.ObjectId]
  -- | CR 510.1 / 702.19b: how the assigning creature divides its power among the recipients.
  --
  -- The Maps are each recipient's lethal threshold (0 on the blocking side,
  -- CR 510.1d); how much of it the step's earlier announcements already pay
  -- (CR 702.19b-c, 702.2c), a recipient paid nothing absent; and a client's
  -- pre-fill hint, read by no validation.
  AssignCombatDamage :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map Recipient.Recipient Natural.Natural -> Map.Map Recipient.Recipient Natural.Natural -> Map.Map Recipient.Recipient Natural.Natural -> Natural.Natural -> Prompt (Map.Map Recipient.Recipient Natural.Natural)
  -- | CR 510.1b-c: whether this creature assigns its combat damage as the option allows.
  ChooseCombatDamageOption :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CombatDamageOption.CombatDamageOption -> Prompt OptionalDecision.OptionalDecision
  -- | CR 510.1a: which measure this creature assigns combat damage equal to, each with its damage.
  ChooseCombatDamageMeasure :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Measure.Measure, Natural.Natural) -> Prompt Measure.Measure
  -- | CR 601.2c: per slot of the object cast, how many targets it takes and the legal recipients.
  --
  -- Only the slots AnnounceTargets settled, so a declined CR 115.6 slot is
  -- absent. The PlayerId is the seat announcing, the controller unless
  -- TargetSlot.chooser says otherwise (CR 115.1), so one announcement can raise
  -- this at several seats, over disjoint slots.
  ChooseTargets :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Natural.Natural, Set.Set Recipient.Recipient) -> Prompt (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
  -- | CR 601.2c: how many targets each variable slot takes, before ChooseTargets and at its seat.
  AnnounceTargets :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Prompt (Map.Map SlotName.SlotName Natural.Natural)
  -- | CR 612 / 608.2d: the two words a text-changing effect swaps, and what the new one may be.
  ChooseWordSwap :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> SlotName.SlotName -> Set.Set WordFamily.WordFamily -> NewWord.NewWord -> Prompt (TextWord.TextWord, TextWord.TextWord)
  -- | CR 205.3: the one subtype of the family a player chooses for an object.
  --
  -- Nothing lists no candidates, every member of the family being legal
  -- (CR 305.6, 205.3m, 205.3j); a list is the only legal ones.
  ChooseSubtype :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> SubtypeFamily.SubtypeFamily -> Maybe (NonEmpty.NonEmpty Subtype.Subtype) -> Prompt Subtype.Subtype
  -- | CR 607.2d: odd or even, for the object the ObjectId names.
  ChooseParity :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt Parity.Parity
  -- | CR 607.2f / 614.12c: one of the card's words, or a letter, for the object the ObjectId names.
  ChooseWord :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Text.Text -> Prompt Text.Text
  -- | CR 701.23a / 701.23j: which offered places an "and/or" search looks through, one or more.
  ChooseSearchZones :: Decider.Decider -> PlayerId.PlayerId -> Set.Set SearchPlace.SearchPlace -> Prompt (Set.Set SearchPlace.SearchPlace)
  -- | CR 701.23 / 701.23b: which matching cards the searcher finds, at most the Natural.
  --
  -- Fewer is legal for a hidden zone (CR 400.2) stating a quality, or an "up
  -- to" or "any number"; Parun.Engine.Resolve completes a short answer from a
  -- public zone.
  Search :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt [ObjectId.ObjectId]
  -- | CR 608.2g: the cast during a library search, one entry per half and facing (CR 709.3, 708.4).
  CastWhileSearching :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)] -> Prompt (Maybe (ObjectId.ObjectId, CardName.CardName, Facing.Facing))
  -- | CR 602.2: the library card whose ninjutsu is activated during a search of its library, if any.
  ActivateWhileSearching :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 601.2b / 602.2b: the value of X, or of a count a cost announces, before targets.
  --
  -- The Naturals are the least value the card permits and the greatest legally
  -- announceable now, or Nothing where a free mana ability pays for every value
  -- (CR 605.3a).
  --
  -- Advisory: the answer is filtered against neither. One the player can't pay
  -- is reversed (CR 734.1) as its CR 601.2h payment fails; the caller's own
  -- gate refuses one the card does not permit (CR 101.1, CR 101.2).
  ChooseX :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> SlotName.SlotName -> Natural.Natural -> Maybe Natural.Natural -> Prompt XDecision.XDecision
  -- | CR 702.42a: whether the spell is entwined, before ChooseModes; the Cost it adds (CR 601.2f).
  ChooseEntwine :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Keyword -> Prompt EntwineDecision.EntwineDecision
  -- | CR 702.140c: which side of the target creature a mutating spell goes on, as it RESOLVES.
  --
  -- The ObjectIds are the resolving spell and the creature. Never elided:
  -- CR 731.2a makes the two answers differ.
  ChooseMutateSide :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt MutateSide.MutateSide
  -- | Which side of a permanent a creature goes to (Problematic Volcano).
  --
  -- The ObjectIds are the creature and the permanent.
  ChooseSide :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt SeatSide.SeatSide
  -- | CR 701.61a: which half of forage the forager takes.
  --
  -- The ObjectId is the spell or ability resolving, or the one whose CR 602.1a
  -- activation cost is being paid.
  ChooseForage :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt ForageMode.ForageMode
  -- | CR 701.48a: which branch of learning the learner takes, or Nothing; the ObjectId resolves.
  ChooseLearn :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty LearnMode.LearnMode -> Prompt (Maybe LearnMode.LearnMode)
  -- | CR 701.56a: which way each object with time counters goes, one not chosen absent.
  ChooseTimeTravel :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt (Map.Map ObjectId.ObjectId TimeTravelChoice.TimeTravelChoice)
  -- | CR 701.30c / 101.4: which end of their library a clashing player puts their revealed card on.
  --
  -- The first ObjectId is the spell or ability resolving, the second that
  -- player's card. The NonEmpty is EVERY card revealed in the clash, the Seq
  -- the earlier decisions (CR 101.4b).
  --
  -- Elided only where the card is that player's whole library, both ends then
  -- being one position.
  ChooseClash :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (PlayerId.PlayerId, ObjectId.ObjectId) -> Seq.Seq (PlayerId.PlayerId, LibraryPosition.LibraryPosition) -> Prompt LibraryPosition.LibraryPosition
  -- | CR 601.2b: how many times an optional additional cost is paid (CR 702.33a, 118.8b).
  --
  -- After ChooseModes and before ChooseCost. The Maybe Natural is the limit
  -- across the spell's instances of it, Nothing for "any number of times", and
  -- an answer past it is rejected. The KeywordInstance names the one instance
  -- asked about where each is asked apart (Keyword.paidPerInstance).
  ChooseKicker :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> OptionalCostSource.OptionalCostSource -> Maybe KeywordInstance.KeywordInstance -> Maybe Natural.Natural -> Prompt KickerDecision.KickerDecision
  -- | CR 702.27a: whether buyback is paid, after ChooseKicker and before ChooseCost (CR 601.2b).
  --
  -- The Cost is what buying back adds (CR 601.2f).
  ChooseBuyback :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Keyword -> Prompt BuybackDecision.BuybackDecision
  -- | CR 702.47a/b: which cards in hand are spliced onto the spell, in the order they happen.
  --
  -- After ChooseBuyback and before ChooseCost (CR 601.2b). Each offer is a card
  -- and the splice cost it adds; an answer naming a card twice or one not
  -- offered is rejected.
  ChooseSplice :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)] -> Prompt [ObjectId.ObjectId]
  -- | CR 702.132a: which other player assists the spell, asked of the caster before CR 601.2g.
  ChooseAssistant :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt (Maybe PlayerId.PlayerId)
  -- | CR 702.132a / 118.3: how much generic mana the assisting player pays, at most the Natural.
  --
  -- Asked of THEM once CR 601.2g's windows have closed. Not raised where only
  -- some mana may pay the cost's X (ChooseCost asks).
  ChooseAssistAmount :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 903.9a: whether the owner returns their commander from a graveyard or exile.
  --
  -- The Seq is what the same check's earlier questions were answered
  -- (CR 101.4b), empty for CR 903.9b's offer.
  ReturnCommander :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Prompt CommandZoneDecision.CommandZoneDecision
  -- | CR 616.1e / 903.9b: whether a controller, not the owner, applies the owner's offer first.
  ChooseCommandZoneOfferFirst :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 608.2d: which end of a library a card arrives at where the effect leaves it open.
  --
  -- The Natural is how many cards stay above the upper option, which a Top
  -- answer picks: 0 for the top itself, 1 for "second from the top".
  ChooseLibraryEnd :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt LibraryPosition.LibraryPosition
  -- | CR 401.4 / 608.2c: the order of cards arriving at one end of a library, inward from that end.
  ArrangeLibraryArrivals :: Decider.Decider -> PlayerId.PlayerId -> LibraryPosition.LibraryPosition -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 401.4 / 608.2c: the order of cards put back where they were in a library, from the top.
  ArrangeLibraryCards :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 608.2d: the order of cards an effect names in a hand, first to last, moving none of them.
  ArrangeHandCards :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 404.3 / 404.2: the order of cards in a graveyard, top down, in the slots they hold.
  --
  -- Cards put there at once are asked about only while the owner's
  -- Parun.Types.GraveyardOrder is Matters, cards an effect reorders always.
  ArrangeGraveyardCards :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt GraveyardArrangement.GraveyardArrangement
  -- | CR 601.2b / 700.2a: the legal modes the PlayerId chooses (CR 700.2e), before X and targets.
  --
  -- A Seq because CR 700.2d may let one mode be chosen twice.
  ChooseModes :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> Prompt (Seq.Seq ModeIndex.ModeIndex)
  -- | CR 707.5 / 614.1c / 614.12a: which permanent an entering object copies, Nothing declining.
  ChooseCopyTarget :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 208.2b / 614.1c: which of the shapes an entering object becomes, an index into the list.
  ChooseEntryOption :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [EntryOption.EntryOption (GrantedAbility.GrantedAbility Card.Card)] -> Prompt Natural.Natural
  -- | CR 702.136a / 614.1c: whether riot takes the +1\/+1 counter (Exercises) or haste (Declines).
  ChooseRiot :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 702.98a / 614.1c: whether unleash takes the +1\/+1 counter.
  ChooseUnleash :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 702.104a \/ 614.1c: whether tribute N is paid, asked of the chosen OPPONENT.
  ChooseTribute :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1c / 119.4: whether N life is paid so the permanent enters untapped (CR 119.4b for 0).
  ChoosePayLifeOnEntry :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1c / 406.4: whether N cards go from exile to graveyards as the permanent enters.
  ChoosePutExiledOnEntry :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1c: which card or permanent pays Parun.Types.EntryPrice's price, Nothing declining.
  --
  -- By being revealed from hand (CR 701.20a), beheld (CR 701.4a) or returned to
  -- hand (CR 614.13a).
  ChooseRevealOnEntry :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 105.4: a colour chosen for the object, from those (CR 105.1) not already chosen for it.
  ChooseColor :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Color.Color -> Prompt Color.Color
  -- | CR 702.158b / 704.5u / 702.158d: which offered mark the object gets, a sector or sprocket.
  ChooseDesignation :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Designation.Designation -> Prompt Designation.Designation
  -- | CR 105.4 / 106.3: which mana a resolving object adds when the type is not settled.
  --
  -- Also which type mana a player would lose becomes (CR 616.1), and a choice
  -- of colorless or a colour for the object (CR 105.2c).
  ChooseManaType :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaType.ManaType -> Prompt ManaType.ManaType
  -- | CR 205.2a: which of the offered card types a player chooses.
  ChooseCardType :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty CardType.CardType -> Prompt CardType.CardType
  -- | CR 607.2d: which of the offered keyword abilities a player chooses.
  ChooseKeyword :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Keyword.Keyword -> Prompt Keyword.Keyword
  -- | CR 201.4: the card name a player chooses, the Filter being CR 201.4a's restriction.
  --
  -- No candidate list: every card in the Oracle card reference is on offer,
  -- which the engine does not hold, so Parun.Interpreter.policingCardNames
  -- judges the answer. An offer the engine does hold rides in the Filter as an
  -- Or of HasName.
  --
  -- The Seq is the names earlier choosers chose (CR 101.4b).
  ChooseCardName :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Filter Keyword.Keyword -> Seq.Seq (PlayerId.PlayerId, CardName.CardName) -> Prompt CardName.CardName
  -- | CR 111.4: the name a player makes up for a token, up to this many letters where limited.
  --
  -- Any name of the form Parun.Engine.MadeUpName.accepted takes, a card's
  -- included. The ObjectId is the token, or the source where the token isn't
  -- made yet; the CardName is a name to fall back on, the token's own type.
  NameToken :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe Natural.Natural -> CardName.CardName -> Prompt CardName.CardName
  -- | CR 608.2c: whether the Filter holds of cards hidden from the guesser (CR 400.2).
  --
  -- The ObjectId is the guess's source and never a card.
  ChooseGuess :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Filter Keyword.Keyword -> Prompt GuessAnswer.GuessAnswer
  -- | CR 614.12a / 608.2d: which player, wherever the candidates leave the chooser out.
  --
  -- The OpponentPurpose is what the answer is for, where one object can ask
  -- twice at once; Nothing otherwise.
  ChooseOpponent :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe OpponentPurpose.OpponentPurpose -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | CR 310.9a: which player protects the battle, as it enters and again under CR 310.11.
  --
  -- The Seq is what the same check's earlier questions were answered
  -- (CR 101.4b), empty as the battle enters.
  ChooseProtector :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Prompt PlayerId.PlayerId
  -- | CR 614.12a / 608.2d: which player, where the candidates include the chooser.
  --
  -- The ObjectId is the entering permanent, the resolving source, the banding
  -- creature (CR 805.9), or the ante card (CR 407.2).
  ChoosePlayer :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | CR 726.4 / 727.4: which active player takes a departing holder's crown (CR 805.2).
  --
  -- Or which of the active team's players performs their draws next (CR 805.6a,
  -- 121.2d).
  ChooseActivePlayer :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | An order over one player's triggered abilities, a permutation of the entries' indices.
  --
  -- At Parun.Engine.Engine.orderPending it is CR 603.3b's stack order, the last
  -- named resolving FIRST; at Parun.Engine.Event.Trigger.delayedPending it is
  -- CR 101.4c's asking order, the first named asked first.
  OrderTriggers :: Decider.Decider -> PlayerId.PlayerId -> [TriggerEntry.TriggerEntry] -> Prompt [Natural.Natural]
  -- | CR 615.7: how much of a shield's remaining points goes to each simultaneous damage event.
  --
  -- One Natural per offered event, each at what the divisions already made
  -- leave of it; the ObjectId is the effect's source and the payload's Natural
  -- what there is to divide.
  AllocateDamage :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [DamageEvent.DamageEvent] -> Natural.Natural -> Prompt [Natural.Natural]
  -- | CR 616.1: which applicable replacement effect applies next, an index, re-asked (CR 616.1f).
  --
  -- Or which counted row is divided next over simultaneous hits (CR 615.7).
  -- Elided where the candidates are indistinguishable in effect and, where
  -- Replacement.readsApplier, in CR 109.5's "you".
  ChooseReplacement :: Decider.Decider -> PlayerId.PlayerId -> [ReplacementEntry.ReplacementEntry] -> Prompt Natural.Natural
  -- | CR 702.52a: which graveyard card a draw is replaced by dredging, milling its Natural, or none.
  --
  -- Asked where nothing but dredge can replace the draw; ChooseReplacement
  -- offers the dredges beside anything else (CR 616.1).
  ChooseDredge :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (ObjectId.ObjectId, Natural.Natural) -> Prompt (Maybe (ObjectId.ObjectId, Natural.Natural))
  -- | CR 614.1a: whether a draw is replaced by the ObjectId's reveal, and down to which kind.
  ChooseLandOrNonland :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt (Maybe LandOrNonland.LandOrNonland)
  -- | CR 614.1a: whether the first ObjectId's optional redirect applies to the second's card.
  ChooseRedirect :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1a: whether an optional substitution, the ObjectId its source, replaces the event.
  --
  -- Elided only where taking it is impossible (CR 608.2d).
  ChooseSubstitute :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1a / 608.2d: which token kind is created, by index; past the end is the first.
  ChooseTokenKind :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Card.Card -> Prompt Natural.Natural
  -- | CR 701.21a: which matching permanents are sacrificed to pay a cost, the Natural how many.
  --
  -- The Seq is what the players before this one in an edict's APNAP pass
  -- already chose, or the earlier payers of a CR 118.12 offer took (CR 101.4b).
  ChooseSacrifices :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 406.2: which cards are exiled from the payer's graveyard to pay a cost.
  ChooseExilesFromGraveyard :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 702.167a: which objects, from battlefield and graveyard at once, are exiled to craft.
  --
  -- The Bool is "one or more": False makes the Natural the exact count, True a
  -- MINIMUM the answer may exceed.
  ChooseMaterials :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Bool -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 701.59a / 406.2: which objects are exiled to pay a threshold cost, each with its share.
  --
  -- Their CardTally's TOTAL compares to the first Natural as the Comparison
  -- says, with at least the second Natural of them. NEVER elided: whether the
  -- answer is forced is a question about subsets.
  ChooseExilesTotalling :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardTally.CardTally -> [(ObjectId.ObjectId, TallyShare.TallyShare)] -> Comparison.Comparison -> Natural.Natural -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | Any number of the candidates, the empty set included, at most the Natural where there is one.
  --
  -- The AnyNumberOf says what they are and what is done to them. The Seq is
  -- what the loop (Scratch.loopPicks) or each-player pass this is asked in has
  -- picked so far, beside who picked it (CR 101.4b).
  ChooseAnyNumber :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> AnyNumberOf.AnyNumberOf -> [ObjectId.ObjectId] -> Maybe Natural.Natural -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 700.3: which of the separated piles, any possibly empty (CR 700.3d), the player takes.
  --
  -- The ObjectId is the effect's source, or the one the choice is for. The Seq
  -- is ChooseAnyNumber's. Also CR 406.4: which exiled card, or face-down pile
  -- to draw one out of.
  ChoosePile :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Set.Set ObjectId.ObjectId) -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 608.2d: which one matching permanent an effect or cost acts on, asked once per pick.
  --
  -- For a creature entering blocking (CR 509.4) the ObjectId is that creature.
  -- The Seq is ChooseAnyNumber's; the counter kind, the one the pick puts a
  -- counter of (CR 122.6).
  ChoosePermanent :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Maybe (CounterKind.CounterKind Keyword.Keyword) -> Prompt ObjectId.ObjectId
  -- | CR 702.122a / 701.21a: which permanents are tapped or sacrificed to reach a total power.
  --
  -- The Natural is a threshold rather than a size. Never elided, forcedness
  -- being a question about subsets. Each candidate carries its power.
  ChooseForTotalPower :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> TotalPowerAct.TotalPowerAct -> [(ObjectId.ObjectId, Integer)] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 601.2f / 701.26: which permanents are tapped, or untapped by the TapState, to pay a cost.
  ChooseTaps :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> TapState.TapState -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 118.1: which permanents are returned to their owners\' hands to pay a cost.
  ChooseReturns :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 118.1 / 406.2: which permanents, or cards in the payer\'s hand, are exiled to pay a cost.
  ChooseExiles :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 118.1: which ONE permanent loses the counters of one kind a cost names.
  ChooseCounterRemoval :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 118.1 / 601.2h / 608.2d: how many counters of one kind come off each, the Natural in all.
  --
  -- The Map is what each candidate carries; an answer that does not add up is
  -- rejected.
  ChooseCounterRemovalAmong :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Map.Map ObjectId.ObjectId Natural.Natural -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 118.1 / 601.2h / 608.2d: ChooseCounterRemovalAmong where the Natural is a floor.
  ChooseCounterRemovalAtLeast :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Map.Map ObjectId.ObjectId Natural.Natural -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 608.2d: ChooseCounterRemovalAmong where the Natural is a cap, so none is an answer.
  ChooseCounterRemovalUpTo :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Map.Map ObjectId.ObjectId Natural.Natural -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 608.2d: how much of the second Natural, counters or damage, each candidate gets.
  --
  -- The answer names at least the first Natural of the candidates, each getting
  -- at least one, and sums to it; or none where the first is 0.
  ChooseDistribution :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Natural.Natural -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 601.2d / 115.7f: what each of a slot's targets gets of the Dividing, each at least one.
  ChooseDivision :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Dividing.Dividing -> NonEmpty.NonEmpty Recipient.Recipient -> Prompt (Map.Map Recipient.Recipient Natural.Natural)
  -- | CR 122.1 / 601.2h / 608.2d: how many counters of EACH kind come off each permanent.
  --
  -- The Map is what each candidate carries, and the CounterSpread how the
  -- Natural binds the answer. The Seq is what the players before this one chose
  -- to remove where several do at once (CR 101.4b).
  ChooseMixedCounterRemoval :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CounterSpread.CounterSpread -> Natural.Natural -> Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural) -> Seq.Seq (PlayerId.PlayerId, Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)) -> Prompt (Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  -- | CR 122.1 / 608.2d: ChooseMixedCounterRemoval for the counters players carry.
  ChoosePlayerCounterRemoval :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CounterSpread.CounterSpread -> Natural.Natural -> Map.Map PlayerId.PlayerId (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural) -> Prompt (Map.Map PlayerId.PlayerId (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural))
  -- | CR 701.3a: where an attached permanent is moved to, its current host left out (CR 701.3b).
  --
  -- Or which host a created Aura token enters attached to (CR 608.2d). The
  -- PlayerId is the resolving controller for one named destination, and the
  -- subject's controller for several (CR 303.4d, CR 301.5c). The offer is the
  -- card's text, so CR 303.4j is left to the player.
  ChooseAttachment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 303.4k / 614.1e: whether an Aura turned face up is attached (CR 704.5m if not).
  ChooseTurnUpAttachment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | Which of several costs the named player pays, or which ability offers one.
  --
  -- CR 118.12's options, ahead of Prompt.ChooseToPay; CR 601.2b's alternative
  -- and additional costs, after modes and before X and targets; CR 702.51b's,
  -- 702.66b's, 702.126b's and 701.67a's substitutes, once CR 601.2g's mana
  -- window has closed; CR 702.37e's morph cost; which CR 702.35a madness
  -- ability exiled a discarded card; and which part of a total cost's generic
  -- mana CR 702.132a's assisting player pays.
  --
  -- The candidates are filtered by payability at all but madness's, and an
  -- answer outside them is rejected. Each carries the keyword ability that
  -- offered it, so equal costs offered by different abilities are two answers
  -- (CR 601.2b, 702.152a, 702.152b).
  --
  -- The Seq is ChooseToPay's, empty at every moment but the first; the CostStep
  -- says whether this is CR 601.2b's moment.
  ChooseCost :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CandidateCost.CandidateCost] -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> CostStep.CostStep -> Prompt CandidateCost.CandidateCost
  -- | CR 601.3 / 305.1: which permission a play of the ObjectId is made under, Nothing for none.
  --
  -- Asked only where two would differ in the budget spent or the rider given
  -- (CR 400.7h, 400.7i).
  ChoosePlayPermission :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)) -> Prompt (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone))
  -- | CR 601.3 / 305.1: which permission the ObjectId itself holds it is played under, if any.
  ChooseHeldPermission :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Maybe ExilePlayPermission.ExilePlayPermission) -> Prompt (Maybe ExilePlayPermission.ExilePlayPermission)
  -- | CR 601.2h / 508.1j / 509.1f: the order a total cost's non-mana instructions are paid in.
  --
  -- Each is the components it is written as, beside the object whose cost it is
  -- part of; once per pass (Parun.Engine.Cost.paidInSecondPass).
  OrderCostComponents :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Keyword))] -> Prompt [Natural.Natural]
  -- | CR 713.8a / 731.3a: the order a permanent's component cards are put away, first put in first.
  OrderComponentCards :: Decider.Decider -> PlayerId.PlayerId -> Zone.Zone -> [PrintingId.PrintingId] -> Prompt [Natural.Natural]
  -- | CR 123.5c: which component keeps its stickers, by index; one past the end is the first.
  ChooseStickerKeeper :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PrintingId.PrintingId -> Prompt Natural.Natural
  -- | CR 608.2f / 701.44d / 707.10d: the order of a per-object batch over one player's objects.
  --
  -- The PlayerId is the resolving controller, the exploring seat or the copying
  -- controller. Groups are asked in APNAP order (CR 101.4).
  OrderForEach :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [Recipient.Recipient] -> Prompt [Natural.Natural]
  -- | CR 608.2d: which of the members a loop swept its body runs for, as LoopMembers allows.
  ChooseLoopMembers :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> LoopMembers.LoopMembers -> [Recipient.Recipient] -> Prompt (Set.Set Recipient.Recipient)
  -- | CR 608.2d: whether an Effect.Repeat, or an until-loss FlipCoin, goes again.
  --
  -- The Natural is how many times it has run or been won, so two asks of one
  -- loop differ.
  ChooseRepeat :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 615.5 / 608.2d: whether a shield's optional additional effect runs.
  --
  -- The ObjectId is the shield's source; the set and the Natural, the damage's
  -- sources and the amount prevented.
  ChoosePreventionRider :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 615.1a / 614.9: whether an optional prevention or redirection applies.
  --
  -- The first ObjectId is the effect's source, the second the damage's; the
  -- Natural is the amount the Recipient would be dealt.
  ChoosePrevention :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Recipient.Recipient -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 613.7m: the order of timestamps one player's objects receive at once, earliest first.
  --
  -- CR 713.8b / 731.3b ask it of the exiler instead
  -- (Parun.Engine.Restamp.orderFor).
  OrderTimestamps :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 605.3: the order one player activates a batch of mana abilities in, first named first.
  OrderActivations :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 616.1 / 101.4c: the order one player's permanents apply their as-enters replacements in.
  OrderEntries :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 315.5a: which of the hands a player drew as the game began they keep, by index.
  KeepHand :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty [ObjectId.ObjectId] -> Prompt Natural.Natural
  -- | CR 103.5: whether the player takes a mulligan, once per round in turn order until they keep.
  DeclareMulligan :: Decider.Decider -> PlayerId.PlayerId -> MulliganOffer.MulliganOffer -> Prompt MulliganDecision.MulliganDecision
  -- | CR 103.5: which cards of the redrawn hand, the Natural how many, go to the bottom, ordered.
  Bottom :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt [ObjectId.ObjectId]
  -- | CR 103.5b: an action allowed "any time they could mulligan"; Nothing declines.
  --
  -- Offered before each DeclareMulligan and after each action taken.
  MulliganAction :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  -- | CR 103.6: an opening-hand action once mulligans are complete, until the player declines.
  --
  -- A card acted on is not offered again (CR 103.6b,
  -- Parun.Types.HandWindowCap).
  OpeningHandAction :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  -- | CR 103.3: a card in their deck a player begins the game with elsewhere, before the shuffle.
  --
  -- Face.gameStartActions' of each; Nothing declines, and one taken is asked
  -- again while the deck holds another.
  DeckAction :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  -- | CR 603.5 / 608.2d: whether the named player exercises the printed "may" of one clause.
  --
  -- Named by its mode and clause (CR 608.2e), asked in APNAP order; the Seq is
  -- the earlier answers (CR 101.4b). Elided where the clause is inert or
  -- impossible (Parun.Engine.Resolve.clauseIsInert,
  -- Parun.Engine.Resolve.Common.clauseIsImpossible).
  ChooseOptional :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> Seq.Seq (PlayerId.PlayerId, OptionalDecision.OptionalDecision) -> Prompt OptionalDecision.OptionalDecision
  -- | CR 608.2d's "or": which of a mode's mutually exclusive clauses happens.
  --
  -- Once per group, chooser and member (OrElse.forEach, the Recipient), before
  -- ChooseOptional. A CR 701.55a villainous choice elides nothing (CR 701.55b),
  -- and each seat's answer is performed before the next is asked (CR 701.55d).
  --
  -- The Seq is the branches the earlier choosers announced, each with the
  -- objects a later player knows they chose for it (CR 101.4b). The Bool offers
  -- "neither" (Nothing) where every branch carries a decline of its own
  -- (CR 603.5, CR 118.12).
  ChooseClause :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> Maybe Recipient.Recipient -> NonEmpty.NonEmpty ClauseIndex.ClauseIndex -> Bool -> Seq.Seq (PlayerId.PlayerId, Maybe ClauseIndex.ClauseIndex, Set.Set ObjectId.ObjectId) -> Prompt (Maybe ClauseIndex.ClauseIndex)
  -- | CR 608.2g: whether the player casts the card a resolving effect allows them to (CR 310.12b).
  --
  -- The CardName is the half CR 712.8a puts on the stack and the Facing how it
  -- is cast (CR 708.4).
  OfferedCast :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Prompt OptionalDecision.OptionalDecision
  -- | CR 111.1 / 707.2: whether the player creates a token that's a copy of the ObjectId's card.
  OfferedTokenCopy :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Prompt OptionalDecision.OptionalDecision
  -- | CR 601.3 / 709.3 / 712.8b / 716.3: WHICH CAST an OfferedCast makes, asked before the "may".
  --
  -- An object, a name AND a facing (CR 702.37c, 702.168b) per option: the offer
  -- ranges over cards and over the halves of one (CR 709.3).
  ChooseOfferedCastSpell :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> Prompt (ObjectId.ObjectId, CardName.CardName, Facing.Facing)
  -- | CR 702.94a / 121.9: whether the drawn card is revealed for miracle, before OfferedCast.
  --
  -- Asked once per miracle ability, named by its cost, until one is taken
  -- (CR 702.94b).
  OfferedMiracleReveal :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> KeywordCost.KeywordCost Keyword.Keyword -> Prompt OptionalDecision.OptionalDecision
  -- | CR 701.25b / 701.38d / 121.9 / 611.2a: whether the player takes up one ability's "may" grant.
  OfferedExtra :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerEffect.PlayerEffect -> Prompt OptionalDecision.OptionalDecision
  -- | CR 118.12 / 118.12a: whether the named player pays the cost an object offers.
  --
  -- Once per payment in APNAP order. Not asked where CR 118.3 leaves only
  -- declining, nor for CR 118.12's mandatory limb (Parun.ResolveSpec's
  -- "Victimize with no creature to sacrifice"). The Seq is the earlier payers'
  -- answers (CR 101.4b).
  ChooseToPay :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> PayOffer.PayOffer -> Cost.Cost Keyword.Keyword -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> Prompt PaymentDecision.PaymentDecision
  -- | CR 601.2b / 107.4f: whether 2 life or mana pays a Phyrexian symbol, one prompt per symbol.
  --
  -- A hybrid Phyrexian symbol then asks AnnounceHybridHalf. Also CR 601.2h, for
  -- a plain colored symbol 2 life may pay, once the mana window has shut.
  AnnouncePhyrexianPayment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty PhyrexianPayment.PhyrexianPayment -> Prompt PhyrexianPayment.PhyrexianPayment
  -- | CR 601.2b: the nonhybrid equivalent for CR 107.4e's monocolored hybrid ({2\/R}).
  AnnounceHybridPayment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaType.ManaType -> NonEmpty.NonEmpty HybridPayment.HybridPayment -> Prompt HybridPayment.HybridPayment
  -- | CR 601.2b: which mana type CR 107.4e's colour\/colour hybrid ({G\/U}) takes.
  --
  -- (data/scenarios/mana-symbol's "the OTHER floats")
  AnnounceHybridHalf :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty ManaType.ManaType -> Prompt ManaType.ManaType
  -- | CR 118.7e / 106.8: which half of a hybrid symbol a reduction applies to or an effect adds.
  --
  -- Not filtered by payability.
  ChooseHybridHalf :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty ManaSymbol.ManaSymbol -> Prompt ManaSymbol.ManaSymbol
  -- | CR 601.2f / 601.2h: which total the payer takes, of those the reductions' orders reach.
  --
  -- Or those its amounts reach, for a reduction by one of several
  -- (AppliedReduction.orElse), or a confined X's ways to be spent. Cheapest first; not filtered by
  -- payability.
  ChooseReducedCost :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaCost.ManaCost -> Prompt ManaCost.ManaCost
