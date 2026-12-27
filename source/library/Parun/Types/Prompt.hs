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
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.RollAdjustment as RollAdjustment
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.SearchPlace as SearchPlace
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.SlotName as SlotName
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
-- one posture: choose, not target (CR 115.1); filter the candidates rather
-- than trusting the answer; raise the prompt only where two or more
-- candidates make it a real choice, unless a "may" or an "any number" makes
-- one candidate a real fork.
data Prompt r where
  ChooseAction :: Decider.Decider -> PlayerId.PlayerId -> [Action.Action] -> Prompt Action.Action
  -- | CR 104.3a. No Decider: CR 724.6 needs the ask to reach the true player.
  Concede :: PlayerId.PlayerId -> Prompt Concession.Concession
  -- | CR 807.5b: which of these turn markers' stacks, by number, a player with
  -- priority for each acts on next.
  ChooseTurnMarker :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | CR 733.2a: which of these passes, newest first, to propose repeating and
  -- how many times, or Nothing to take the proposal back.
  ProposeShortcut :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ShortcutPass.ShortcutPass -> Prompt (Maybe ShortcutRepeat.ShortcutRepeat)
  -- | CR 733.2b: accept a proposed shortcut (Nothing), or stop it at one of
  -- these points, where the player asked has priority and could do something
  -- else.
  ReviewShortcut :: Decider.Decider -> PlayerId.PlayerId -> ShortcutProposal.ShortcutProposal -> [ShortcutPoint.ShortcutPoint] -> Prompt (Maybe ShortcutPoint.ShortcutPoint)
  Shuffle :: [ObjectId.ObjectId] -> Prompt [ObjectId.ObjectId]
  -- | CR 730.2 \/ 103.1c: a starting player drawn at random from these
  -- players -- a subgame's seats, or the players claiming to be the starting
  -- player -- and the turn order is then rotated to begin with them. No
  -- Decider: randomness is not a choice.
  RandomFirstPlayer :: NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | Which object randomness named (Parun.Types.ObjectRef.RandomCard,
  -- Parun.Types.ObjectRef.RandomCardInGraveyard, Parun.Types.ObjectRef.OneAmong at random,
  -- Parun.Types.DiscardCards' selection).
  -- Neither Decider nor PlayerId: randomness is not a choice, so who it is
  -- asked of is unobservable; the caller filters the answer back.
  RandomObject :: NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 103.2d: which of these sheet positions randomness draws next.
  -- RandomObject's reasons for carrying neither Decider nor PlayerId.
  RandomStickerSheet :: NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | Which card randomness named out of a printed spellbook
  -- (Parun.Types.Conjure's card list) or the reference cards a conjure's or a
  -- copy's filter admits (Prompt.ReferenceCards). RandomObject's shape and its reasons for
  -- carrying neither Decider nor PlayerId, over NAMES rather than object ids
  -- because a conjure's candidates are card data and no object exists yet; the
  -- caller filters the answer back to a candidate.
  RandomCard :: NonEmpty.NonEmpty CardName.CardName -> Prompt CardName.CardName
  -- | Which card its controller CHOSE out of a printed spellbook (Follow the
  -- Tracks's "conjure a card of your choice from Follow the Tracks's
  -- spellbook"). RandomCard's payload, and its own constructor rather than that
  -- one reused: CR 701.9b's distinction, so it carries the Decider and the seat
  -- RandomCard deliberately does not. Asked only for two or more candidates,
  -- and the caller filters the answer back to one.
  ChooseConjuredCard :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty CardName.CardName -> Prompt CardName.CardName
  -- | Which number randomness named from the first Natural to the second, each
  -- equally likely: which of the top N places of a library a conjured card goes
  -- to, 1 being the top (Parun.Types.LibraryDepth.AtRandomInTop), the number
  -- an Effect.ChooseNumber at random binds, a ChosenQuality.Number at random
  -- (Haktos the Unscarred), or the position of the pile an Effect.ChooseGroup
  -- at random takes (Whims of the Fates), or of the selection of modes a
  -- ModeSelection.ChooseExactlyAtRandom takes (Typhoid Mary, Fractured).
  -- RandomObject's reasons for carrying neither Decider nor PlayerId; asked
  -- only for two or more numbers, and the caller clamps the answer into range.
  RandomNumber :: Natural.Natural -> Natural.Natural -> Prompt Natural.Natural
  -- | Which player randomness named out of the offered set
  -- (Parun.Types.Effect.ChoosePlayerAtRandom, Parun.Engine.Setup.randomSeating's
  -- next seat, CR 806.3 / 807.3); RandomObject's shape, asked only for two or
  -- more.
  --
  -- ONE prompt where the deciding twin is two (ChooseOpponent beside
  -- ChoosePlayer), because those two differ over an interpreter contract about
  -- the CHOOSER -- whether the seat being asked is in the offer -- and this one
  -- has no Decider to make that promise about. The offer is the whole question:
  -- the payload's PlayerScope may put the resolving controller in it (Strax,
  -- Sontaran Nurse) or leave them out (Ruhan of the Fomori), and Parun.CardSpec's
  -- Strax case proves the first.
  RandomPlayer :: NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | Which target randomness named for a slot filled at random
  -- (Parun.Types.TargetSlot's and Parun.Types.ChangeTargets' selection), one
  -- draw per target over every recipient the slot is offered, players and
  -- objects alike, so an "any target" draw is uniform over both kinds.
  -- RandomObject's reasons for carrying neither Decider nor PlayerId; asked
  -- only for two or more.
  RandomTarget :: NonEmpty.NonEmpty Recipient.Recipient -> Prompt Recipient.Recipient
  -- | Which branch of a CR 608.2d group randomness drew, by its ordinal
  -- (Parun.Types.OrElse's selection), one draw per branch the group runs.
  -- RandomObject's reasons for carrying neither Decider nor PlayerId; asked only
  -- for two or more, and the caller filters the answer back.
  RandomClause :: NonEmpty.NonEmpty ClauseIndex.ClauseIndex -> Prompt ClauseIndex.ClauseIndex
  -- | CR 706.1a: what an N-sided die came up -- CR 706.2's natural result, the
  -- instruction's modifier added afterwards. RandomObject's reasons for
  -- carrying neither Decider nor PlayerId.
  RollDie :: Natural.Natural -> Prompt Natural.Natural
  -- | CR 108.1 / 201.4: which card in the Oracle card reference a name
  -- belongs to, Nothing where the reference holds none. Asked of the
  -- interpreter after every Prompt.ChooseCardName answer, since the engine holds
  -- no reference. RollDie's reasons for carrying neither Decider nor PlayerId.
  LookUpCard :: CardName.CardName -> Prompt (Maybe Card.Card)
  -- | CR 108.1: the names of the cards in the Oracle card reference the filter
  -- admits, the Integer being the bound Filter.Measures' EnclosingAmount reads.
  -- Asked of the interpreter by a conjure or a copy that picks from the
  -- reference (Parun.Types.ConjureCards.Reference,
  -- Parun.Types.CopyOriginal.AtRandom), since the engine holds no reference;
  -- the pick is then RandomCard's. LookUpCard's reasons for carrying neither
  -- Decider nor PlayerId.
  ReferenceCards :: Filter.Filter Keyword.Keyword -> Maybe Integer -> Prompt [CardName.CardName]
  -- | CR 108.1: every name in the Oracle card reference the filter admits
  -- under the reading, judged off printed characteristics. Asked of the
  -- interpreter once per filter a live Parun.Types.Modification's
  -- AddNamesMatching carries (CR 612.7), since the projection that reads the
  -- answer cannot ask, and by a random card name (CR 201.4). LookUpCard's
  -- reasons for carrying neither Decider nor PlayerId.
  ReferenceNames :: NameReading.NameReading -> Filter.Filter Keyword.Keyword -> Prompt [CardName.CardName]
  -- | CR 706.4: which result of one roll instruction the roller uses (Valiant
  -- Endeavor's "roll two d6 and choose one result"); the answer indexes the
  -- results, which are in roll order and may compare equal. A choice and not a
  -- roll, so unlike RollDie above it carries a Decider and the seat. Not
  -- raised where every result is the same number, which no card can tell from
  -- either answer. Also which d20 of several Pokey, the Scallywagg rolled for
  -- Krark's Thumb's coins is kept (the Thumb's "ignore one"), and which of
  -- rolls tied for the lowest CR 706.6 ignores where they differ in thrower,
  -- call, the rerolls they carry or, inside a reroll, face
  -- (Parun.Engine.Dice.ignoreLowest), where no resolving object is at hand;
  -- and which planar die Ichor Elixir's "ignore one" ignores. The Bool is
  -- whether the result chosen is ignored rather than used.
  --
  -- Each result is its number, the player who threw it, the events the die
  -- carries (the natural results it came up, a coin flipped for it), and the
  -- place of each reroll it carries among those the roll's dice carry,
  -- counted from 1 in the order made, which tell apart results reading the
  -- same number (a planar die's event tells its face, CR 901.3a): two
  -- rerolls differing only in the board they came up on, or
  -- in the group they record under, differ in place.
  ChooseDieResult :: Decider.Decider -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> Bool -> NonEmpty.NonEmpty (Natural.Natural, PlayerId.PlayerId, [GameEvent.GameEvent], [Natural.Natural]) -> Prompt Natural.Natural
  -- | CR 706.8b: how many of each stored result on the object the seat
  -- rerolls (Centaur of Attention's "reroll any number of this creature's
  -- stored results"); the Map is what the object has, the answer clamped to
  -- it. Stored results of one kind and value are indistinguishable, so the
  -- answer counts them rather than naming one. Raised for one candidate too,
  -- "any number" including none.
  ChooseStoredRerolls :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map StoredResult.StoredResult Natural.Natural -> Prompt (Map.Map StoredResult.StoredResult Natural.Natural)
  -- | CR 706.2b's first step: whether a reroll a permanent offers is taken
  -- (Clam-I-Am's "you may reroll that die"), or whether a coin just flipped
  -- is reflipped (CR 705.1, Goblin Bookie). A choice and not a roll, so it
  -- carries a Decider and the seat where RollDie above carries neither.
  --
  -- The seat is the MODIFIER's "you" (CR 109.5) and not always the roller: Wall
  -- of Fortune reaches every player's roll and puts the "may" -- and the cost --
  -- on the Wall's controller.
  --
  -- The ThrowResults are what every die of the roll came up, in roll order,
  -- the NATURAL result each shows now, or the planar die's face (CR 901.3a),
  -- and the Natural indexes the one the
  -- offer rerolls: rule 706.2b hands the offer that die's result, and Night
  -- Shift of the Living Dead's ruling lets the seat see all of them before
  -- deciding. A coin is the face it landed on, beside every coin its flipper
  -- flipped at once. Each is beside the object or player it was thrown for,
  -- where it was for one (Rakdos, the Showstopper). What other players threw at
  -- once is in Parun.Types.Scratch's thrownBeside. The die's SIZE is not
  -- here: every offer in force has already been matched against it, so it
  -- narrows nothing the seat is deciding.
  --
  -- The Cost is CR 706.2a's "associated cost", Nothing where the modifier states
  -- none -- or the activation cost of an ability activated inside the roll
  -- (Goblin Bookie, ActivationRestriction.DuringThrow). Raised only once the payer can afford it, Prompt.ChooseToPay's posture
  -- for CR 118.12 -- so an accepted offer is one that goes through.
  --
  -- Never elided. CR 706.2a's "may" makes one offer a real fork, and the two
  -- answers are two different numbers on the board.
  Rethrow :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe Recipient.Recipient, ThrowResult.ThrowResult) -> Natural.Natural -> Maybe (Cost.Cost Keyword.Keyword) -> Prompt OptionalDecision.OptionalDecision
  -- | CR 706.2b's first step over several dice: which of the natural results
  -- the payer rolled at the same time a reroll modifier reaching any number of
  -- them rerolls, for its one cost (Monitor Monitor's "reroll one or more dice
  -- you rolled"). The answer indexes the results, in roll order; the empty set
  -- declines. Rethrow's seat and cost, for its reasons.
  RerollDice :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ThrowResult.ThrowResult -> Maybe (Cost.Cost Keyword.Keyword) -> Prompt (Set.Set Natural.Natural)
  -- | CR 706.2b's second step: whether an increase-or-decrease modifier a
  -- permanent offers is taken, on which die, and which way (Night Shift of the
  -- Living Dead's "you may pay 1 life. If you do, increase or decrease the
  -- result by 1"). Nothing declines; the Natural in the answer indexes the
  -- results.
  --
  -- Asked once the instruction's every die has come up, with all the results
  -- in roll order, since the printed ruling lets the roller see them all before
  -- picking the one to shift. The results are Integers, unclamped: the
  -- instruction's own modifier may have taken one below zero, and CR 706.2
  -- clamps nothing before the last modifier; the planar die is its face, which
  -- no amount moves (CR 901.9d). Rethrow's seat and cost, for its
  -- reasons; the lone Natural is the amount.
  AdjustDieRoll :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Either PlanarDieFace.PlanarDieFace Integer) -> Natural.Natural -> Maybe (Cost.Cost Keyword.Keyword) -> Prompt (Maybe (Natural.Natural, RollAdjustment.RollAdjustment))
  -- | CR 706.2b: which of two or more competing modifiers the player who
  -- rolled applies next, an index into the candidates, each named by the object
  -- stating it and the die it reaches, by its place in the roll and its natural
  -- result, which tells apart two dice showing the same number (Nothing: the
  -- whole roll); re-asked after each one applies or is declined.
  ChooseRollModifier :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (Maybe ObjectId.ObjectId, Maybe (Natural.Natural, ThrowResult.ThrowResult)) -> Prompt Natural.Natural
  -- | CR 705.1: which face a flipped coin came up, asked after CallCoin (CR
  -- 705.2). RandomObject's reasons for carrying neither Decider nor PlayerId.
  FlipCoin :: Prompt CoinFace.CoinFace
  -- | CR 705.2: the face the flipping player calls before the coin comes up;
  -- a face-only flip asks no call.
  CallCoin :: Decider.Decider -> PlayerId.PlayerId -> Prompt CoinFace.CoinFace
  -- | CR 705.1 / 614.1a: which face the flipper keeps when a replacement settled
  -- one flip out of several coins (Krark's Thumb's "ignore one"). A choice and
  -- not a flip, so unlike FlipCoin above it carries a Decider and the seat.
  --
  -- The answer is a FACE where ChooseDieResult's indexes its results, because
  -- rule 705.1 designates only two sides: two coins showing the same face are the
  -- same answer, so the candidates are the DISTINCT faces that came up and every
  -- face the prompt is raised with is one of them. Not raised where every coin
  -- agrees, which no card can tell from either answer.
  --
  -- Beside them, every flip the flipper made at once (CR 608.2f), each as the
  -- object or player it was made for, where it was for one (Rakdos, the
  -- Showstopper), beside the faces of the coins flipped for it, and the place
  -- of the one being decided:
  -- the Thumb's ruling, "you will know the results of all simultaneous flips
  -- before choosing which to ignore". Another player's are in
  -- Parun.Types.Scratch's thrownBeside.
  ChooseCoinResult :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty CoinFace.CoinFace -> [(Maybe Recipient.Recipient, [CoinFace.CoinFace])] -> Natural.Natural -> Prompt CoinFace.CoinFace
  -- | CR 514.1 / 701.9b. The [ObjectId] is the hand; the Natural is how many to
  -- discard; the Seq is ChooseSacrifices'.
  ChooseDiscard :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt [ObjectId.ObjectId]
  -- | CR 701.22a: the top cards of the scrying player's library, top-first;
  -- the answer is (bottom, top), each reading from that end inward.
  ChooseScry :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt ([ObjectId.ObjectId], [ObjectId.ObjectId])
  -- | CR 701.25a: ChooseScry's payload, the first list going to the graveyard
  -- in the order it is put there (CR 404.3).
  ChooseSurveil :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt ([ObjectId.ObjectId], [ObjectId.ObjectId])
  -- | CR 701.29a: the first PlayerId is the fatesealer, asked and shown the
  -- cards; the second is the library's owner. ChooseScry's answer.
  ChooseFateseal :: Decider.Decider -> PlayerId.PlayerId -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt ([ObjectId.ObjectId], [ObjectId.ObjectId])
  -- | CR 701.44a: whether the exploring permanent (first ObjectId) bins the
  -- revealed nonland card (second).
  ChooseExplore :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 507.1 / 703.4h: which opponent is the defending player; not asked
  -- with one candidate (CR 506.2).
  ChooseDefender :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | CR 601.2g / 602.2b: which mana source to activate next while the pool
  -- does not yet cover the cost, once per source; nothing declines (CR
  -- 118.3c). Never elided; the list is collapsed to one source per
  -- interchangeability class (Parun.Engine.Interchangeable). The ManaCost is
  -- the cost being paid, before the pool is spent on it. The last ObjectId is
  -- the spell or ability a decline leaves unpaid, so CR 734.1 reverses it: its
  -- own CR 601.2h / 602.2b payment, with no substitute, assisting player or life
  -- (K'rrik, Son of Yawgmoth) left to pay (CR 702.51b, 702.132a); Nothing at any
  -- other.
  ChooseManaSource :: Decider.Decider -> PlayerId.PlayerId -> ManaCost.ManaCost -> NonEmpty.NonEmpty ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 605.3a: which further source to activate once the pool already
  -- covers the cost, or Nothing to pay; never elided, floating being
  -- observable, and collapsed as ChooseManaSource is.
  ChooseExtraManaSource :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 734.1: whether one mana ability activated while making a reversed
  -- action is reversed too, asked per activation, newest first
  -- (Parun.Engine.Cost.reverseIllegal).
  ReverseManaAbilities :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 116.2c / 605.3a: whether to pay this much life for one mana of this type
  -- at this point of a mana window, asked on every pass and never elided
  -- (Parun.Engine.Cost.payManaWindowThen); Channel is no mana ability, so it is
  -- no ChooseManaSource candidate.
  PayLifeForMana :: Decider.Decider -> PlayerId.PlayerId -> Natural.Natural -> ManaType.ManaType -> Prompt OptionalDecision.OptionalDecision
  -- | CR 605.3b: which mana the source produces, as the mana ability resolves;
  -- candidates are deduplicated by the whole option (Production.manaOptionsOf).
  ChooseManaYield :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaOption.ManaOption -> Prompt ManaOption.ManaOption
  -- | CR 601.2h: which pool unit pays one symbol of a cost, once per mana
  -- spent; elided where every way of paying leaves the same pool
  -- (Parun.Engine.Mana.leftovers).
  ChooseManaToSpend :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ManaUnit.ManaUnit -> Prompt ManaUnit.ManaUnit
  -- | CR 601.2h: which of the spent mana paid the object's X, once its payment
  -- settles; asked only of an object that reads that mana and only where the
  -- payment leaves several pools (Parun.Engine.Cost.recordXShares).
  ChooseManaSpentOnX :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Mana.Mana -> Prompt Mana.Mana
  -- | CR 701.34a: which of the permanents and players holding a counter get
  -- one more of each kind; elided only when both lists are empty.
  ChooseProliferate :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> [PlayerId.PlayerId] -> Prompt (Set.Set ObjectId.ObjectId, Set.Set PlayerId.PlayerId)
  -- | Reverse the Sands' redistribution of life totals (CR 119.7-8): each
  -- chosen player maps to the player whose previous total they take, a
  -- permutation naming at most one member of each team sharing a life total
  -- (CR 810.9f) that Parun.Engine.Resolve checks. Elided below two candidates.
  ChooseRedistribution :: Decider.Decider -> PlayerId.PlayerId -> [(PlayerId.PlayerId, Integer)] -> Prompt (Map.Map PlayerId.PlayerId PlayerId.PlayerId)
  -- | CR 701.54a: which creature becomes the tempted player's Ring-bearer;
  -- not raised for zero, where CR 701.54d still tempts.
  ChooseRingBearer :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.39a: which of the creatures tied for least toughness is
  -- bolstered; the ObjectId is the resolving object.
  ChooseBolster :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.47a / 701.71a: which Army or Jace token gets the counters, read
  -- after the rule's token is created; not raised for zero (CR 701.47b).
  ChooseAmass :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.68a: which creature is blighted, the candidates unnarrowed; not
  -- raised for zero (CR 101.3, CR 701.68b).
  ChooseBlight :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.4a: which object CostComponent.Behold or BeholdAndExile beholds
  -- next -- a card in the payer's hand or a permanent they control, in one pool,
  -- the ObjectId being the object the cost is on. Asked once per object; not
  -- raised where the candidates left are no more than the objects still owed.
  ChooseBehold :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 701.38a / 701.38b: which of the listed choices -- objects, words or
  -- players -- this player votes for; the seats are asked one at a time,
  -- starting with the one the effect specifies and proceeding in turn order.
  -- The Decider may be a player an effect has choose for them (Illusion of
  -- Choice). Not raised for one candidate, where rule 701.38a's list holds a
  -- single choice and voting decides nothing. The Bool offers casting no ballot
  -- (Nothing), Parun.Types.Vote's upToOne, and is then raised for one
  -- candidate too.
  ChooseVote :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (BallotChoice.BallotChoice ObjectId.ObjectId) -> Bool -> Prompt (Maybe (BallotChoice.BallotChoice ObjectId.ObjectId))
  -- | Which one of these counter kinds, the CounterKindFor saying what for
  -- and whether an object's or a player's. Not raised for one kind.
  -- Parun.Engine.Replay answers each CounterKindFor with its own Response
  -- constructor.
  ChooseCounterKind :: Decider.Decider -> PlayerId.PlayerId -> CounterKindFor.CounterKindFor k -> NonEmpty.NonEmpty k -> Prompt k
  -- | CR 122.5: how many counters of each kind a move takes off the first
  -- object onto the second, where the card leaves the count open; the Map is
  -- what the first object has, the answer clamped to it. Raised for one
  -- candidate too, "any number" including none.
  ChooseMovedCounters :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Prompt (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  -- | CR 122.5: ChooseMovedCounters where the card states a floor ("one or
  -- more"), so an empty answer is repaired to one counter of the first kind.
  ChooseMovedCountersAtLeastOne :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> Prompt (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  -- | CR 122.5: how many counters of each kind a move puts onto each of
  -- several destinations, the total the MoveSpread states; the sum comes off
  -- the first object, the tallies clamped in offered order.
  ChooseDistributedMovedCounters :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> MoveSpread.MoveSpread -> Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  -- | ChooseCounterKind with declining added, for the second object: a kind moved
  -- off the first (CR 122.5's "up to one"), or put where there is no first (CR
  -- 608.2d, Bribe Taker's "you may put your choice"). Raised for one candidate
  -- too, and an unoffered kind reads as declining.
  ChooseCounterOrNone :: Decider.Decider -> PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (CounterKind.CounterKind Keyword.Keyword) -> Prompt (Maybe (CounterKind.CounterKind Keyword.Keyword))
  -- | CR 107.14: how much {E} the player pays to an energy Effect.PayAny as
  -- the object resolves; the Natural is their energy, enforced (CR 118.3),
  -- and zero declines the "may". Not raised for a bound of 0, where that same
  -- rule leaves 0 as the only payable amount.
  ChoosePaidEnergy :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 107.1c / 608.2d: the number an Effect.ChooseNumber binds as the object
  -- resolves, the life a life Effect.PayAny pays (CR 119.4), an Effect.Bid's bid, or how many colours a ChosenQuality.Colors
  -- range picks (CR 105.4), or how many copies of a spell go onto the stack
  -- ahead of an additional one (Twinning Staff's ruling), or how many cards a
  -- search chosen at random finds (CR 701.23b), or how much of a damage event
  -- a ceiling spanning its source's recipients prevents from its open share of
  -- the surplus (Cover of Winter's ruling, Parun.Engine.Replacement.claimSurplus), or how much of a
  -- counted row's division goes to the hits settling ahead of the rest (CR 615.7,
  -- Parun.Engine.Replacement.askAllocation); the Natural is its
  -- floor, the NumberFloor what that floor means, the Maybe its bound, the
  -- answer clamped to the bound, and the Set the numbers between them not on
  -- offer, each chosen before (The Toymaker's Trap). Answers as Response.ChoseNumber.
  ChooseNumber :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> NumberFloor.NumberFloor -> Maybe Natural.Natural -> Set.Set Natural.Natural -> Prompt Natural.Natural
  -- | CR 702.155b / 715.3b: which chapter a Saga with read ahead enters on; the
  -- Natural is the final chapter (CR 715.2d), the answer clamped into the
  -- range. Not raised for a range of one, nor for a bound of 0.
  ChooseReadAheadChapter :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 609.7a: which source of damage a prevention or redirection effect
  -- that names one applies to; not raised for zero, where no shield is
  -- installed.
  ChooseDamageSource :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 603.7b: which of several simultaneous occurrences triggers a delayed
  -- triggered ability that fires once (Parun.Engine.Expiry.firesOnce); the
  -- answer indexes the events, which are in log order and may compare equal.
  ChooseDelayedTriggerEvent :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty GameEvent.GameEvent -> Prompt Natural.Natural
  -- | CR 608.2d: which graveyard card a Parun.Types.ObjectRef.ChosenCardInGraveyard
  -- takes; the PlayerId is the chooser, who need not own the graveyard, asked
  -- in APNAP order (CR 101.4). ONE of these per card an exact count names, each
  -- over the candidates the earlier asks left. The Seq is every card the pass
  -- has already taken, beside who took it, which CR 101.4b lets a later chooser
  -- know.
  ChooseCardInGraveyard :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, ObjectId.ObjectId) -> Prompt ObjectId.ObjectId
  -- | CR 608.2d: which card of their own hand a Parun.Types.ObjectRef.ChosenCardInHand
  -- takes, asked once per card with what earlier asks did not take; also
  -- CostComponent.PutCardFromHandOntoBattlefield's question while a
  -- CR 118.12 cost is paid, and CostComponent.MoveCardsFromHand's (one card) and
  -- RevealCardsFromHand's (once per card) while a CR 601.2h one is, where the ObjectId is the
  -- object the cost is on.
  ChooseCardInHand :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 608.2d: which card of a bound group a Parun.Types.ObjectRef.ChosenCardFromAmong
  -- takes, asked once per card with what earlier asks did not take; the
  -- PlayerId is the ref's chooser. Also CR 707.5: which card off the
  -- battlefield a mandatory Parun.Types.AsCopy choice copies (Dinosaur
  -- Headdress's craft materials), the ObjectId the object choosing. Also CR
  -- 707.10e: which of the objects a replacement made of a copy's stated
  -- target the copy targets, the ObjectId the resolving effect. Also CR
  -- 607.2d: which exiled card a ChosenQuality.ExiledCard choice names, the
  -- ObjectId the object choosing. Also CR 608.2d: which of the copies a
  -- Parun.Types.OfferNamedCopy made outside the game is chosen, the ObjectId
  -- the resolving effect.
  ChooseCardFromAmong :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 309.2a \/ 701.49a: which of the dungeon printings they own a venturing
  -- player brings in from outside the game (CR 400.11), there being no object
  -- for it yet.
  ChooseDungeon :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PrintingId.PrintingId -> Prompt PrintingId.PrintingId
  -- | CR 123.3: which available sticker the placer puts on this object.
  -- ChooseDungeon's posture: asked at two or more, filtered rather than trusted.
  ChooseSticker :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty StickerRef.StickerRef -> Prompt StickerRef.StickerRef
  -- | CR 702.33h: ChooseSticker with declining added ("you may put"); raised
  -- for one candidate too, and an unoffered sticker reads as declining.
  ChooseStickerOrNone :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty StickerRef.StickerRef -> Prompt (Maybe StickerRef.StickerRef)
  -- | CR 123.6b: after how many words of this object's name the controller
  -- puts a name sticker's word.
  ChooseNamePosition :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Natural.Natural -> Prompt Natural.Natural
  -- | CR 103.2b \/ 702.139a: which card, if any, a player reveals from outside
  -- the game as their companion, before the game begins. An OutsideCard for
  -- ChooseFromOutsideTheGame's reason: in a subgame a main-game object is
  -- outside the game too (CR 730.4), and which copy is revealed decides what
  -- CR 116.2g's {3} later takes out of the main game (CR 730.4a).
  --
  -- A Maybe, unlike every other pre-game choice: rule 103.2b's "if any players
  -- WISH to reveal" makes declining an answer, so the prompt is raised even where
  -- one card is offered.
  ChooseCompanion :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty OutsideCard.OutsideCard -> Prompt (Maybe OutsideCard.OutsideCard)
  -- | CR 400.11c \/ 730.4: which cards a player brings in from outside the
  -- game, at least the first Natural and at most the second; an OutsideCard
  -- rather than a printing because which zone it leaves decides what triggers
  -- (CR 730.4a). Two copies of one printing are one offer, beside how many
  -- copies there are, which the answer may name once each. Also a search's find
  -- outside the game (CR 701.23j),
  -- asked after its find in the zones, and the opponent's pick among revealed
  -- cards (Parun.Types.OutsidePick), asked of that opponent.
  ChooseFromOutsideTheGame :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (OutsideCard.OutsideCard, Natural.Natural) -> Natural.Natural -> Natural.Natural -> Prompt [OutsideCard.OutsideCard]
  -- | CR 309.5a \/ 701.49b: which arrow out of the current room a venturing
  -- player follows; the ObjectId is the dungeon card.
  ChooseRoom :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty RoomIndex.RoomIndex -> Prompt RoomIndex.RoomIndex
  -- | CR 709.5f \/ 709.5g: which half of a permanent an effect locks or
  -- unlocks, named by the half's own name (CR 709.4a); not raised for an
  -- instruction naming every admitted half.
  ChooseHalf :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty CardName.CardName -> Prompt CardName.CardName
  -- | CR 704.5j: which of two or more same-named legendary permanents its
  -- controller keeps, one prompt per name. Never elided. The Seq is what the
  -- same check's earlier questions were answered (CR 101.4b).
  ChooseLegend :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Prompt ObjectId.ObjectId
  -- | CR 508.1a: which of the legal attackers attack; what each attacks is
  -- ChooseAttackTarget's step (CR 508.1b).
  DeclareAttackers :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [ObjectId.ObjectId]
  -- | CR 508.1b: what one attacking creature attacks, the defending player
  -- first; also CR 508.4's entering-attacking question (CR 506.3b). Elided at
  -- one candidate.
  ChooseAttackTarget :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty AttackTarget.AttackTarget -> Prompt AttackTarget.AttackTarget
  -- | CR 508.1e / 702.22c: which of the chosen attackers are banded with which,
  -- each set one band, each attacker beside what CR 508.1b announced it
  -- attacks. Raised only where a legal band exists.
  DeclareBands :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, AttackTarget.AttackTarget)] -> Prompt [Set.Set ObjectId.ObjectId]
  -- | CR 508.1g / 701.43d: whether one chosen attacker is exerted through one of
  -- its exert paragraphs, by Parun.Types.Exert's `linked`; never elided, CR
  -- 701.43b making an exerted creature exertable again.
  ChooseExert :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> Prompt OptionalDecision.OptionalDecision
  -- | CR 508.1g / 702.154a: which creature, if any, one chosen attacker with
  -- enlist taps -- "up to one", so declining is always an answer and the prompt
  -- is never elided, one candidate included. The candidates are filtered to rule
  -- 702.154a's three conjuncts, so an answer outside them is rejected rather
  -- than repaired.
  ChooseEnlist :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 706.2b / Pippa, Duchess of Dice's ruling: which Die creature a "reroll
  -- any die" resolving inside another roll rerolls, Nothing being the die or
  -- coin under way; asked wherever a Die creature stands, one included.
  ChooseRerolledDie :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 702.99a: the creature, if any, a resolving spell with cipher is
  -- exiled encoded on -- a "may", so declining is always an answer. Not
  -- ChooseTargets (CR 115.1).
  ChooseEncode :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 509.1: the legal blockers, each with the attackers CR 509.1b lets it
  -- block, then the attackers; the answer maps each blocking creature to the
  -- set it blocks (CR 509.1a's one can be raised), a non-blocker absent.
  -- Parun.Engine.Combat.legalBlockDeclaration judges it.
  DeclareBlockers :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> [ObjectId.ObjectId] -> Prompt (Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId))
  -- | CR 700.3 / Camouflage: the defending player's creatures divided into
  -- this many piles, each set one pile and any of them empty (CR 700.3d).
  -- Filtered by Parun.Engine.Combat.dividePiles.
  DividePiles :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt [Set.Set ObjectId.ObjectId]
  -- | CR 510.1 / 702.19b: the assigning creature divides its power among the
  -- recipients; the first Map is recipient to lethal threshold (0 on the
  -- blocking side, CR 510.1d), the second how much of each threshold the
  -- step's attacking creatures announced so far already pay (CR 702.19b-c,
  -- 702.2c; Damage.paidBy), a recipient paid nothing absent.
  -- Damage.wellFormedAssignment and Damage.tiersCleared validate. The third
  -- Map is a hint for a client pre-fill: each recipient's lethal damage from
  -- this source (0 for a player), read by no validation.
  AssignCombatDamage :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map Recipient.Recipient Natural.Natural -> Map.Map Recipient.Recipient Natural.Natural -> Map.Map Recipient.Recipient Natural.Natural -> Natural.Natural -> Prompt (Map.Map Recipient.Recipient Natural.Natural)
  -- | CR 510.1b-c: whether the creature the ObjectId names assigns its
  -- combat damage as the option allows rather than as those rules say. Asked
  -- just before it assigns, wherever the option changes where its damage goes.
  ChooseCombatDamageOption :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CombatDamageOption.CombatDamageOption -> Prompt OptionalDecision.OptionalDecision
  -- | CR 601.2c: per named slot of the object being cast, how many targets it
  -- takes and the legal recipients; only the slots AnnounceTargets settled
  -- are offered, so a declined CR 115.6 slot is absent. The PlayerId is the seat
  -- announcing, which CR 115.1 makes the controller for every slot but one the
  -- card hands to somebody else (Parun.Types.TargetSlot's `chooser`) -- so one
  -- announcement can raise this prompt more than once, at a different seat each
  -- time, over disjoint slots.
  ChooseTargets :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (Natural.Natural, Set.Set Recipient.Recipient) -> Prompt (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
  -- | CR 601.2c, before ChooseTargets: how many targets each variable slot
  -- takes, within a range the board can supply
  -- (Parun.Types.TargetCount.ceilingOn). Its PlayerId is ChooseTargets' -- the
  -- seat announcing those slots, not necessarily the controller.
  AnnounceTargets :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Map.Map SlotName.SlotName (TargetCount.TargetCount, Set.Set Recipient.Recipient) -> Prompt (Map.Map SlotName.SlotName Natural.Natural)
  -- | CR 612: the two words of one of these families a text-changing effect's
  -- slot swaps, asked as the effect is applied (CR 608.2d), and what the new
  -- one may be.
  ChooseWordSwap :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> SlotName.SlotName -> Set.Set WordFamily.WordFamily -> NewWord.NewWord -> Prompt (TextWord.TextWord, TextWord.TextWord)
  -- | CR 205.3: the one subtype of the family a player chooses for an object,
  -- written to ObjectChoices.subtype. Nothing lists no candidates, every member
  -- of the family's closed list being legal (CR 305.6, 205.3m, 205.3j); a
  -- list is the types the card names (Eclipsed Realms), the only legal ones.
  ChooseSubtype :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> SubtypeFamily.SubtypeFamily -> Maybe (NonEmpty.NonEmpty Subtype.Subtype) -> Prompt Subtype.Subtype
  -- | CR 607.2d: odd or even, for the object the ObjectId names
  -- (ChosenQuality.Parity, Gollum, Riddle Master). Both are always legal.
  ChooseParity :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt Parity.Parity
  -- | CR 607.2f / 614.12c: one of the card's words (ChosenQuality.Word,
  -- Citadel Siege), or a letter (ChosenQuality.Letter), for the object the
  -- ObjectId names. Every one is legal.
  ChooseWord :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Text.Text -> Prompt Text.Text
  -- | The printed "and/or" of a multi-place search: which of the offered places
  -- (CR 701.23a's zones, CR 701.23j's outside the game) this searcher looks
  -- through, a nonempty subset (Boonweaver Giant's "may" is why nonempty).
  -- Asked ahead of CR 601.3's offer and the search.
  ChooseSearchZones :: Decider.Decider -> PlayerId.PlayerId -> Set.Set SearchPlace.SearchPlace -> Prompt (Set.Set SearchPlace.SearchPlace)
  -- | CR 701.23 / 701.23b: which of the matching cards across the zones
  -- searched the searcher finds, at most the Natural. Fewer is legal for a
  -- hidden zone (CR 400.2) stating a quality, or an "up to" or "any number";
  -- Parun.Engine.Resolve completes a short answer from a public zone.
  Search :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt [ObjectId.ObjectId]
  -- | CR 608.2g: the re-entrant cast during a library search (Panglacial Wurm),
  -- offered in a loop before the find; one entry per castable half and facing
  -- (CR 709.3, 708.4).
  CastWhileSearching :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, CardName.CardName, Facing.Facing)] -> Prompt (Maybe (ObjectId.ObjectId, CardName.CardName, Facing.Facing))
  -- | CR 601.2b / 602.2b: the value of a variable, before targets -- X, or the
  -- count a cost announces beside it (March of Wretched Sorrow's cards exiled),
  -- named by the SlotName it binds under. The Naturals are the least value the
  -- card permits (CR 101.1's "X can't be 0") and the greatest legally
  -- announceable now (Cast.affordableX, Activatable.affordableX; Cost.maximumX
  -- for CR 101.1's card-stated ceiling), or Nothing where a mana ability costing
  -- nothing pays for every value (CR 605.3a).
  --
  -- Advisory: the answer is filtered against neither. Announcing past what the
  -- player can pay is answered by CR 734.1's reversal of a failed CR 601.2h
  -- payment (#741); outside what the card permits, by the caller's own gate (CR
  -- 101.1, CR 101.2).
  ChooseX :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> SlotName.SlotName -> Natural.Natural -> Maybe Natural.Natural -> Prompt XDecision.XDecision
  -- | CR 702.42a: whether the modal spell is entwined, before ChooseModes; the
  -- Cost is what entwining adds (CR 601.2f).
  ChooseEntwine :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Keyword -> Prompt EntwineDecision.EntwineDecision
  -- | CR 702.140c: which side of the target creature a mutating creature spell
  -- is put on, asked as the spell RESOLVES (CR 702.140c) and not at CR 601.2b's
  -- announcement -- the ObjectIds are the resolving spell and the creature it
  -- merges with. Never elided: CR 731.2a makes the two answers differ in the
  -- merged permanent's every characteristic.
  ChooseMutateSide :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt MutateSide.MutateSide
  -- | CR 701.61a: which half of forage the forager takes -- the ObjectId is the
  -- object the forage hangs on, the spell or ability resolving (Treetop Sentries)
  -- or the one whose CR 602.1a activation cost is being paid (Thornvault
  -- Forager). Raised only where both halves can be carried out, which is what
  -- makes it a choice (Parun.Engine.Forage.forage).
  ChooseForage :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt ForageMode.ForageMode
  -- | CR 701.48a: which branch of learning the learner takes, or Nothing to take
  -- neither -- the rule's two "you may"s, which declining is always an answer to.
  -- The ObjectId is the spell or ability resolving. The NonEmpty is the branches
  -- that can be carried out at all (Parun.Engine.Learn.learn); raised whenever
  -- there is one, since declining is a distinct outcome even then.
  ChooseLearn :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty LearnMode.LearnMode -> Prompt (Maybe LearnMode.LearnMode)
  -- | CR 701.56a: which of the objects with time counters the time traveller
  -- chooses, and which way each chosen one goes. The ObjectId is the spell or
  -- ability resolving; the list is every candidate (Parun.Engine.TimeTravel), and
  -- an object absent from the answer was not chosen at all.
  --
  -- Raised whenever there is ONE candidate, unlike the choose-one prompts beside
  -- it: rule 701.56a's "any number" leaves a lone candidate three outcomes, so
  -- performing the action still decides something.
  ChooseTimeTravel :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt (Map.Map ObjectId.ObjectId TimeTravelChoice.TimeTravelChoice)
  -- | CR 701.30c: which end of their own library a clashing player puts the card
  -- they revealed on. The first ObjectId is the spell or ability resolving; the
  -- second is that player's own revealed card.
  --
  -- The NonEmpty carries EVERY card revealed in the clash beside the player who
  -- revealed it, because rule 701.30c's reveal is simultaneous and public: a
  -- decider sees the other card as well as their own. The Seq is the decisions
  -- the clashing players before this one already made, in APNAP order, which CR
  -- 101.4b lets a later decider know.
  --
  -- Asked of each clashing player in APNAP order (CR 101.4), and elided only
  -- where the revealed card is that player's whole library: both ends are then
  -- the same position (Parun.Engine.Resolve.Common's clash).
  ChooseClash :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (PlayerId.PlayerId, ObjectId.ObjectId) -> Seq.Seq (PlayerId.PlayerId, LibraryPosition.LibraryPosition) -> Prompt LibraryPosition.LibraryPosition
  -- | CR 601.2b: how many times an optional additional cost -- a keyword's
  -- (kicker, multikicker, squad, offspring, replicate or casualty: CR
  -- 702.33a/c, 702.157a, 702.175a, 702.56a, 702.153a) or one the face prints
  -- (CR 118.8b) -- is paid, after ChooseModes and before ChooseCost; the Maybe Natural is the
  -- limit across the spell's instances of it, Nothing for "any number of
  -- times", and an answer past it is rejected. The KeywordInstance names the
  -- one instance asked about where each is asked apart (CR 702.56b, 702.157b,
  -- 702.174a; Keyword.paidPerInstance), Nothing where the question is about
  -- them all.
  ChooseKicker :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> OptionalCostSource.OptionalCostSource -> Maybe KeywordInstance.KeywordInstance -> Maybe Natural.Natural -> Prompt KickerDecision.KickerDecision
  -- | CR 702.27a: whether the spell's buyback cost is paid, after ChooseKicker
  -- and before ChooseCost (CR 601.2b); the Cost is what buying back adds (CR
  -- 601.2f).
  ChooseBuyback :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Keyword -> Prompt BuybackDecision.BuybackDecision
  -- | CR 702.47a/b: which cards in the caster's hand are spliced onto the spell,
  -- and in what order their effects happen, after ChooseBuyback and before
  -- ChooseCost (CR 601.2b). Each offer is a card and the splice cost it adds;
  -- the empty answer splices nothing, and an answer naming a card twice or one
  -- not offered is rejected.
  ChooseSplice :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [(ObjectId.ObjectId, Cost.Cost Keyword.Keyword)] -> Prompt [ObjectId.ObjectId]
  -- | CR 702.132a: which other player assists the spell, asked of the caster
  -- before CR 601.2g's mana window; the candidates are the other players still
  -- in the game, and Nothing declines. Raised even for a single candidate,
  -- declining being an answer on every board, and not raised where the total
  -- cost holds no generic mana.
  ChooseAssistant :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt (Maybe PlayerId.PlayerId)
  -- | CR 702.132a: how much of the generic mana in the spell's total cost the
  -- assisting player pays, asked of THEM once CR 601.2g's windows have closed;
  -- the Natural is the most their pool pays, enforced (CR 118.3), and zero
  -- declines. Not raised for a bound of 0, where zero is the only payable
  -- amount, nor where only some mana may pay the cost's X (ChooseCost).
  ChooseAssistAmount :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt Natural.Natural
  -- | CR 903.9a: whether the owner returns their commander from a graveyard or
  -- exile; declining leaves it until it moves there afresh. The Seq is
  -- ChooseLegend's, empty for CR 903.9b's offer.
  ReturnCommander :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Prompt CommandZoneDecision.CommandZoneDecision
  -- | CR 616.1e / 903.9b: whether the affected object's controller applies the
  -- owner's command-zone offer ahead of the other applicable replacement effects;
  -- asked only when that controller is not the owner.
  ChooseCommandZoneOfferFirst :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 608.2d: which end of a library a card arrives at where the effect
  -- leaves it open; the owner is asked, the text saying "its owner puts it", in
  -- APNAP order, or the countering spell's controller where it says "your
  -- choice" (Hinder). Never elided; a stated end
  -- (Parun.Types.LibraryPlacement.Stated) is not asked.
  -- The Natural is how many cards stay above the upper option, which a Top
  -- answer picks: 0 for the top itself, 1 for "second from the top".
  ChooseLibraryEnd :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt LibraryPosition.LibraryPosition
  -- | CR 401.4 / 608.2c: the player arranges two or more cards arriving at one
  -- end of a library at once -- the owner, or the player the text names
  -- (Agonizing Memories' caster) -- or moved to one end of a side deck (Pools
  -- of Becoming's "on the bottom of your planar deck in any order"); the answer
  -- permutes the indices, reading from that end inward.
  ArrangeLibraryArrivals :: Decider.Decider -> PlayerId.PlayerId -> LibraryPosition.LibraryPosition -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 401.4 / 608.2c: the player arranges two or more cards an effect puts
  -- back into their owner's library at the positions those cards already occupy
  -- (Ponder, Cruel Fate); the answer permutes the indices, reading from the top
  -- of the library inward.
  --
  -- No LibraryPosition, which is the difference from ArrangeLibraryArrivals
  -- above: nothing arrives, so there is no end for the effect to have stated.
  -- Asked at two or more cards, rule 401.4's own count being where one order
  -- stops being the only order.
  ArrangeLibraryCards :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 404.3 / 404.2: the player arranges two or more cards in a graveyard,
  -- from the top down, into the slots they hold: cards put there at once, asked
  -- only while the owner's Parun.Types.GraveyardOrder is Matters, or cards an
  -- effect lets them reorder (Fossil Find), asked always.
  ArrangeGraveyardCards :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt GraveyardArrangement.GraveyardArrangement
  -- | CR 601.2b / 700.2a: the modes, before X and targets, from the legal ones;
  -- a Seq because CR 700.2d may let one mode be chosen twice. A forced
  -- selection is not asked. The PlayerId chooses, the caster's opponent under
  -- CR 700.2e (Fatal Lore).
  ChooseModes :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> Prompt (Seq.Seq ModeIndex.ModeIndex)
  -- | CR 707.5 / 614.1c / 614.12a: which permanent an object entering as a copy
  -- copies, Nothing being the card's "may" declined; asked at one candidate,
  -- not at none.
  ChooseCopyTarget :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 208.2b / 614.1c: which of the offered shapes an entering object becomes
  -- (Primal Plasma), an index into the list, written into the copiable
  -- snapshot (CR 707.2).
  ChooseEntryOption :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [EntryOption.EntryOption] -> Prompt Natural.Natural
  -- | CR 702.136a / 614.1c: whether riot takes the +1\/+1 counter (Exercises)
  -- or haste. Never elided.
  ChooseRiot :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 702.98a / 614.1c: whether unleash takes the +1\/+1 counter; its own
  -- constructor so a transcript cannot answer one as-enters "may" as another.
  ChooseUnleash :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 702.104a \/ 614.1c: whether tribute N is paid, asked of the OPPONENT the
  -- entering creature's controller chose rather than of the controller -- the arm
  -- above's shape with the decider and the answering seat moved. Never elided:
  -- the two answers are a bigger creature against the card's own
  -- tribute-wasn't-paid trigger.
  ChooseTribute :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1c with CR 119.4: whether N life is paid as the permanent enters
  -- so it enters untapped; not asked below N life, a zero amount excepted (CR
  -- 119.4b).
  ChoosePayLifeOnEntry :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1c with CR 406.4: whether N cards are put from exile into their
  -- owners' graveyards as the permanent enters, the cards then picked through
  -- ChoosePile; not asked with fewer than N to choose from.
  ChoosePutExiledOnEntry :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1c with CR 701.20a / 701.4a / 614.13a: which matching hand card is
  -- revealed, or permanent beheld or returned to hand, as the permanent enters
  -- to pay Parun.Types.EntryPrice's price, Nothing declining; raised at one
  -- candidate too.
  ChooseRevealOnEntry :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Maybe ObjectId.ObjectId)
  -- | CR 105.4: a colour chosen for the object (Parun.Engine.Event's
  -- chooseQuality), from those (CR 105.1) not already chosen for it.
  ChooseColor :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Color.Color -> Prompt Color.Color
  -- | Which of the offered marks the object is given: CR 702.158b's sector, for
  -- the creature CR 704.5u assigns or the ability source whose CR 702.158d
  -- choice it is, or the Unstable FAQ's sprocket, for the Contraption being
  -- assembled.
  ChooseDesignation :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Designation.Designation -> Prompt Designation.Designation
  -- | CR 105.4 / 106.3: which mana a resolving object adds when the type it
  -- names is not settled, from Parun.Engine.Production.produced. Also CR 616.1: which
  -- type the mana a player would lose becomes, the object one whose effect it is.
  -- Also CR 105.2c: a choice of colorless or a colour for the object
  -- (ColorlessOption.OrColorless), offered as the types naming them.
  ChooseManaType :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaType.ManaType -> Prompt ManaType.ManaType
  -- | CR 205.2a: which of the offered card types a player chooses (Storage
  -- Matrix's untap step choice, CR 502.3).
  ChooseCardType :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty CardType.CardType -> Prompt CardType.CardType
  -- | CR 201.4: the card name a player chooses, as an object enters (CR 614.1c)
  -- or as a resolution instructs (CR 608.2d); the Filter is CR 201.4a's
  -- restriction, and the PlayerId is the chooser, asked in APNAP order. The Seq
  -- is the names the choosers before this one already chose (CR 101.4b).
  --
  -- No candidate list: rule 201.4's offer is every card in the Oracle card
  -- reference, which is not a set the engine holds. The answer is judged on the
  -- far side of Parun.Engine.Engine.runGameAsked instead, by
  -- Parun.Interpreter.policingCardNames, which resolves the name and matches the
  -- Filter against it. An offer the engine does hold (CR 707.13's names,
  -- Parun.Types.ChooseCardName's `among`) rides in the Filter as an Or of
  -- HasName.
  ChooseCardName :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Filter Keyword.Keyword -> Seq.Seq (PlayerId.PlayerId, CardName.CardName) -> Prompt CardName.CardName
  -- | CR 608.2c: whether a Guess's proposition, the Filter, holds of cards
  -- hidden from the guesser (CR 400.2), the ObjectId being the guess's source
  -- and never a card; never elided.
  ChooseGuess :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Filter Keyword.Keyword -> Prompt GuessAnswer.GuessAnswer
  -- | Which opponent a card's text names, as a permanent enters (CR 614.12a),
  -- which opponent an entering Aura enchants (CR 303.4f; Archnemesis), at
  -- resolution for CR 701.29a's fateseal, for a resolving
  -- Parun.Types.Effect.ChoosePlayer whose scope leaves the chooser out
  -- (Skullwinder), or at CR 601.2c for which opponent ANNOUNCES a slot the
  -- controller does not (CR 801.5a, Cuombajj Witches), or which chosen opponent
  -- a proliferate gives their team's shared counter (CR 701.34b); the chooser
  -- is CR 109.5's "you" at entry, the rule's actor at the fateseal and the
  -- proliferate, and the ability's controller at the announcement.
  --
  -- The OpponentPurpose is what the answer is for, where one object can ask
  -- twice at once: the slot announced (Volcanic Offering), or CR 702.174a's
  -- promise of one gift instance as its cost is paid. Nothing for every other
  -- choice.
  ChooseOpponent :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe OpponentPurpose.OpponentPurpose -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | CR 310.9a: which player protects the battle, chosen by its controller as
  -- it enters and again under CR 310.11's state-based action; the candidates
  -- are Parun.Engine.Battle.protectorCandidates. The Seq is ChooseLegend's,
  -- empty as the battle enters.
  ChooseProtector :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Seq.Seq (PlayerId.PlayerId, CheckAnswer.CheckAnswer) -> Prompt PlayerId.PlayerId
  -- | CR 614.1c with CR 614.12a: which player the entering permanent's
  -- controller chooses (Stuffy Doll), or an entering Aura enchants (CR
  -- 303.4f; Curse of Death's Hold), or, at resolution, which player a
  -- resolving effect's chooser picks (CR 608.2d; Stadium Vendors), or which
  -- active player a banding creature's controller names under CR 805.9
  -- (Parun.Engine.Damage.blockerChooser), or which winner takes an ante card
  -- after a team's win (CR 407.2 / 104.2c, Parun.Engine.Ante.payOut), or which
  -- member a team chooses for a "set each player's life total" (CR 810.9d), or
  -- which chosen teammate a proliferate gives the team's shared counter (CR
  -- 701.34b) -- the ObjectId is the entering permanent, the resolving source, the banding
  -- creature, or the ante card. The candidates
  -- come from the caller, and this constructor rather than ChooseOpponent above
  -- is the one raised exactly when they include the chooser.
  ChoosePlayer :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | CR 726.4 / 727.4 with CR 805.2: which active player takes a departing
  -- holder's monarch, then initiative, under the shared team turns option; or
  -- which of the active team's players performs their draws next (CR 805.6a,
  -- 121.2d).
  ChooseActivePlayer :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PlayerId.PlayerId -> Prompt PlayerId.PlayerId
  -- | An order over one player's triggered abilities, a permutation of the
  -- entries' indices. At Parun.Engine.Engine.orderPending it is CR 603.3b's
  -- stack order, the last named resolving first, elided unless two or more
  -- and observable (Parun.Engine.Engine.orderInert, CR 117.3b); at
  -- Parun.Engine.Event.Trigger.delayedPending it is CR 101.4c's asking order, the first
  -- named asked first, elided on the count alone.
  OrderTriggers :: Decider.Decider -> PlayerId.PlayerId -> [TriggerEntry.TriggerEntry] -> Prompt [Natural.Natural]
  -- | CR 615.7: how much of a counted shield's or redirect's remaining points
  -- goes to each of two or more simultaneous damage events it covers, one
  -- Natural per offered event, each at what the divisions already made leave
  -- of it; the ObjectId is the effect's source and the payload's Natural what
  -- there is to divide; asked only where two or more divisions differ.
  AllocateDamage :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [DamageEvent.DamageEvent] -> Natural.Natural -> Prompt [Natural.Natural]
  -- | CR 616.1: which of the applicable replacement effects applies next, an
  -- index into the candidates, re-asked per iteration (CR 616.1f), or which
  -- counted row is divided next over simultaneous hits (CR 615.7,
  -- Parun.Engine.Replacement.askSeat); elided where the candidates are
  -- indistinguishable in effect and, where Replacement.readsApplier, in CR
  -- 109.5's "you".
  ChooseReplacement :: Decider.Decider -> PlayerId.PlayerId -> [ReplacementEntry.ReplacementEntry] -> Prompt Natural.Natural
  -- | CR 702.52a: whether a draw is replaced by dredge -- Exercises mills the
  -- payload's N and returns the card in the graveyard the ObjectId names,
  -- Declines leaves the draw standing. Its own constructor for the as-enters
  -- answers' reason. Never elided: rule 702.52a's "you may" is a real choice
  -- wherever Parun.Engine.Replacement.applies offers the row.
  ChooseDredge :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1a: whether a draw is replaced by Abundance's reveal, whose source
  -- the ObjectId names, and which kind it reveals down to; Nothing leaves the
  -- draw standing. Never elided, ChooseDredge's reason.
  ChooseLandOrNonland :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt (Maybe LandOrNonland.LandOrNonland)
  -- | CR 614.1a: whether an optional redirect ("you may put it on top of your
  -- library instead", Library of Leng) whose source is the first ObjectId
  -- applies to the moving card the second names. Never elided, ChooseDredge's
  -- reason.
  ChooseRedirect :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1a: whether an optional substitution whose source the ObjectId
  -- names replaces the player's coin flip or die roll ("you may instead roll a
  -- d20", Pokey, the Scallywagg), draw ("instead you may skip that draw",
  -- Island Sanctuary), step or turn (CR 614.10b, Fasting, Time Vault), token
  -- creation ("you may instead create", Mirrormind Crown) or permanent's entry
  -- (CR 614.1c, "you may have this land enter tapped", Mariposa Military Base).
  -- Never elided, ChooseDredge's reason, but where taking it is impossible (CR
  -- 608.2d, The Mimeoplasm with one creature card to exile).
  ChooseSubstitute :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | CR 614.1a: which of the token kinds a token replacement whose source the
  -- ObjectId names offers ("that many ... Cat ... or that many ... Dog", Jinnie
  -- Fay, Jetmir's Second) its controller substitutes, by index, each by its
  -- card's name; an index past the end reads as the first. Asked only for two
  -- or more.
  ChooseTokenKind :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty CardName.CardName -> Prompt Natural.Natural
  -- | CR 701.21a: which of the payer's matching permanents are sacrificed to
  -- pay a cost, the Natural how many; asked only with more candidates than the
  -- count. Not ChooseTargets: CR 115.1 makes a target only what the word
  -- names. The Seq is what the players before this one in an edict's APNAP pass
  -- already chose, or the earlier payers of a CR 118.12 offer took (CR 101.4b).
  ChooseSacrifices :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 406.2: which cards are exiled from the payer's graveyard to pay a
  -- cost; ChooseSacrifices' payload, posture and elision.
  ChooseExilesFromGraveyard :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 702.167a: which objects are exiled as a craft ability's [materials],
  -- the arm above's payload, posture and elision over TWO zones at once -- the
  -- payer's battlefield and their graveyard, which CR 702.167b reads one
  -- criterion across. Its own constructor rather than the arm above, whose name
  -- states a zone this pool is not confined to.
  --
  -- The Bool is rule 702.167a's "one or more": False makes the Natural the exact
  -- count the arms above state, True makes it a MINIMUM the answer may exceed.
  -- Carried rather than inferred, because the answerer cannot tell the two apart
  -- from the pool and the number alone, and an engine that guessed would be
  -- choosing how many to exile for the payer.
  ChooseMaterials :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Bool -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 701.59a / 406.2: which objects are exiled to pay a threshold cost,
  -- their CardTally's TOTAL comparing to the first Natural as the Comparison
  -- says, and at least the second Natural of them. The arm above\'s payload read
  -- as a threshold, which is ChooseForTotalPower\'s relation to ChooseTaps
  -- -- and NEVER elided for its reason: whether the answer is forced is a
  -- question about subsets, so eliding it would decide for the player. Each
  -- candidate carries its share of it, so the answerer can judge a total without
  -- reading the board.
  ChooseExilesTotalling :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardTally.CardTally -> [(ObjectId.ObjectId, TallyShare.TallyShare)] -> Comparison.Comparison -> Natural.Natural -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | Any number of the candidates, the empty set included, at most the Natural
  -- where there is one; the AnyNumberOf says what they are and what is done to
  -- them. Asked at one candidate, where declining is a second answer, and
  -- skipped at zero. Parun.Engine.Replay answers each AnyNumberOf with its own
  -- Response constructor. The Seq is what the loop (Scratch.loopPicks) or
  -- each-player pass this is asked in has picked so far, beside who picked it
  -- (CR 101.4b).
  ChooseAnyNumber :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> AnyNumberOf.AnyNumberOf -> [ObjectId.ObjectId] -> Maybe Natural.Natural -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 700.3: which of the piles an effect separated objects into the player
  -- takes, any of them possibly empty (CR 700.3d). Elided where the piles are
  -- alike. The object is the effect's source, or the one the choice is for
  -- (Effect.ChooseGroup's `about`). Answers as Response.ChosePile. The Seq is
  -- ChooseAnyNumber's. Also CR 406.4: which exiled card, or which face-down pile
  -- to draw one out of, pays a CostComponent.PutExiledIntoGraveyard or is
  -- picked at resolution or for an EntryPrice.PutExiledIntoGraveyard, a card the
  -- payer may name being a pile of one.
  ChoosePile :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Set.Set ObjectId.ObjectId) -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 608.2d: which one of the matching permanents a resolving effect acts
  -- on (Parun.Types.ChosenPermanents at HowMany.Exactly), asked once per pick;
  -- at none the instruction is impossible (CR 101.3). Not ChooseTargets (CR
  -- 115.1, CR 115.10a). Also CR
  -- 509.4: which attacker a creature entering blocking blocks, the ObjectId
  -- then being that creature. Also CR 701.3a: the one destination a group of
  -- attachments moves to (Parun.Types.Effect's AttachAll), and the one object
  -- a chosen Parun.Types.ObjectRef.OneAmong names. Also CR 616.1:
  -- which Opposition Agent's exile applies to a search's finds. Also CR
  -- 608.2d: which creature of a paired fight's other group the ObjectId fights
  -- (Ezuri's Predation). Also which permanent that is a die a "reroll any die"
  -- rerolls outside a roll (Parun.Types.Effect's Rethrow). Also CR 701.3d:
  -- which permanent a CostComponent.Unattach cost unattaches. The Seq is
  -- ChooseAnyNumber's. The counter kind, where there is one, is the one the
  -- pick puts a counter of (CR 122.6, Exotic Pets' "either of those tokens"
  -- asked once per kind).
  ChoosePermanent :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId) -> Maybe (CounterKind.CounterKind Keyword.Keyword) -> Prompt ObjectId.ObjectId
  -- | CR 702.122a / 701.21a: which permanents are tapped, or sacrificed where
  -- the TotalPowerAct says so, to reach a total power, the Natural a threshold
  -- rather than a size (Parun.Engine.Cost validates the sum). Never elided,
  -- forcedness being a question about subsets. Answers as Response.ChoseTaps or
  -- Response.ChoseSacrifices by its act. Each candidate carries its power,
  -- ChooseExilesTotalling\'s reason.
  ChooseForTotalPower :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> TotalPowerAct.TotalPowerAct -> [(ObjectId.ObjectId, Integer)] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | Which permanents are tapped, or untapped where the TapState says so, to
  -- pay a cost naming how many (CR 601.2f, 701.26); ChooseSacrifices' shape and
  -- elision. Answers as Response.ChoseTaps.
  ChooseTaps :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> TapState.TapState -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | Which permanents are returned to their owners\' hands to pay a cost naming
  -- how many (CR 118.1); ChooseTaps\' shape, answering as Response.ChoseReturns
  -- so a replay cannot tap what it should have returned.
  ChooseReturns :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | Which permanents, or cards in the payer\'s hand, are exiled to pay a cost
  -- naming how many (CR 118.1, 406.2); ChooseReturns\' shape, answering as
  -- Response.ChoseExiles.
  ChooseExiles :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt (Set.Set ObjectId.ObjectId)
  -- | CR 118.1 as a cost: which ONE permanent loses the counters of one kind a
  -- cost names (Zameck Guildmage). ChooseBlight's shape rather than ChooseTaps',
  -- the count being counters and not objects, and elided at one candidate.
  ChooseCounterRemoval :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 118.1 as a cost / CR 601.2h: how many of the counters of one kind a
  -- cost names come off each permanent, the payer dividing the Natural among them
  -- (Novijen Sages); the Map is what each candidate carries. Elided where only
  -- one division exists, and an answer that does not add up is rejected. Also
  -- CR 608.2d's division of an effect's counters of one kind (Overseer of Vault
  -- 76).
  ChooseCounterRemovalAmong :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Map.Map ObjectId.ObjectId Natural.Natural -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 118.1 as a cost / CR 601.2h: ChooseCounterRemovalAmong where the
  -- Natural is a floor, so the payer also settles how many come off (Ooze
  -- Flux). Elided only where the candidates carry exactly the floor. Also CR
  -- 608.2d's "any number" at a floor of zero (Galloping Lizrog).
  ChooseCounterRemovalAtLeast :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Map.Map ObjectId.ObjectId Natural.Natural -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 608.2d: ChooseCounterRemovalAmong where the Natural is a cap, so none
  -- is an answer (Sensational Spider-Man). Never elided.
  ChooseCounterRemovalUpTo :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Map.Map ObjectId.ObjectId Natural.Natural -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 608.2d: how much of the second Natural each candidate gets -- new
  -- counters, or a part of damage -- the answer naming only candidates, at
  -- least the first Natural of them, each at least one, summing to it; or none
  -- where the first is 0. Elided at one candidate that must be named.
  ChooseDistribution :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Natural.Natural -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt (Map.Map ObjectId.ObjectId Natural.Natural)
  -- | CR 601.2d / 115.7f: what each of a slot's targets gets of the Dividing,
  -- the answer naming every one, each at least one. Elided where only one
  -- division exists.
  ChooseDivision :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Dividing.Dividing -> NonEmpty.NonEmpty Recipient.Recipient -> Prompt (Map.Map Recipient.Recipient Natural.Natural)
  -- | CR 122.1 / CR 601.2h: how many counters of EACH kind come off each
  -- permanent, where a cost names no kind (Tayam, Luminous Enigma), or an effect
  -- does not (Eventide's Shadow, CR 608.2d); the Map is what each candidate
  -- carries, and the CounterSpread how the Natural binds the answer. Elided
  -- where only one division exists.
  ChooseMixedCounterRemoval :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CounterSpread.CounterSpread -> Natural.Natural -> Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural) -> Prompt (Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural))
  -- | CR 122.1 / CR 608.2d: ChooseMixedCounterRemoval for the counters players
  -- carry (Price of Betrayal's "or opponent"). Elided where only one division
  -- exists.
  ChoosePlayerCounterRemoval :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CounterSpread.CounterSpread -> Natural.Natural -> Map.Map PlayerId.PlayerId (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural) -> Prompt (Map.Map PlayerId.PlayerId (Map.Map PlayerCounterKind.PlayerCounterKind Natural.Natural))
  -- | CR 701.3a: where an effect moving an attached permanent puts it, the
  -- current host excluded (CR 701.3b); the offer is the card's text, so CR
  -- 303.4j is left to the player. Elided at one candidate. The PlayerId is the
  -- resolving controller for one named destination (CR 608.2d) and the
  -- subject's controller for several (CR 303.4d, CR 301.5c). Also CR 608.2d:
  -- which legal host a created Aura token enters attached to, among several
  -- the effect names (Dunbarrow Revivalist's "one of them").
  ChooseAttachment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt ObjectId.ObjectId
  -- | CR 303.4k with CR 614.1e: whether an Aura turned face up exercises its
  -- printed "you may attach it"; never elided, declining leaving it to CR
  -- 704.5m.
  ChooseTurnUpAttachment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Prompt OptionalDecision.OptionalDecision
  -- | Which of several costs the named player pays. Asked at six moments, all
  -- of them "which cost", which is why one constructor serves all: CR 118.12\'s
  -- choice among a resolution-time cost\'s options, ahead of Prompt.ChooseToPay
  -- (Parun.Engine.Resolve.Common.payGateAgreed); CR 601.2b\'s payable alternative and additional costs, after modes and
  -- before X and targets (CR 118.9b makes an alternative cost optional); CR
  -- 702.51b\'s, CR 702.66b\'s, CR 702.126b\'s and CR 701.67a\'s substitutes once the
  -- total cost is locked in and CR 601.2g\'s mana window has closed
  -- (Parun.Engine.Cost.announceSubstitutions); CR 702.37e\'s morph cost, for a
  -- card printing more than one (Parun.Engine.FaceDown.turnFaceUp); and CR
  -- 616.1\'s choice of which CR 702.35a madness ability exiled a discarded card,
  -- offered as the costs they settle to and unfiltered, since nothing is paid yet
  -- (Parun.Engine.Event.Caused.madnessChoice); and which part of a total
  -- cost's generic mana CR 702.132a's assisting player pays, where some of it is
  -- an X only some mana may pay (Parun.Engine.Cost.payAssist). The candidates are
  -- filtered by payability at all but the fifth, and an answer outside them is
  -- rejected.
  -- Each carries the keyword ability that offered it, so two equal costs
  -- offered by different abilities are two answers (CR 601.2b, 702.152a), and so
  -- are two equal instances of blitz (CR 702.152b).
  -- The Seq is ChooseToPay's, empty at every moment but the first; the
  -- CostStep says whether this is CR 601.2b's moment.
  ChooseCost :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CandidateCost.CandidateCost] -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> CostStep.CostStep -> Prompt CandidateCost.CandidateCost
  -- | CR 601.3 / 305.1: which of the permissions admitting a play of the
  -- ObjectId it is made under (Nothing = none of them); asked only where two
  -- would differ in the budget spent or the rider given (CR 400.7h, 400.7i).
  ChoosePlayPermission :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone)) -> Prompt (Maybe (ObjectId.ObjectId, CastFromZone.CastFromZone))
  -- | CR 601.3 / 305.1: which of the permissions the ObjectId itself holds a
  -- play of it is made under (Nothing = none of them); asked only
  -- where two would differ (#5294).
  ChooseHeldPermission :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (Maybe ExilePlayPermission.ExilePlayPermission) -> Prompt (Maybe ExilePlayPermission.ExilePlayPermission)
  -- | CR 601.2h / 508.1j / 509.1f: the order the non-mana instructions of a
  -- total cost are paid in, each the components it is written as
  -- (CostComponent.OneInstruction) beside the object whose cost it is part of, a
  -- permutation of their indices, once per pass
  -- (Parun.Engine.Cost.paidInSecondPass); asked only where observable
  -- (Parun.Engine.Cost.orderPass).
  OrderCostComponents :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Keyword))] -> Prompt [Natural.Natural]
  -- | CR 713.8a: the order the owner puts a melded permanent's component cards
  -- into their graveyard or library, first named put in first. CR 731.3a says
  -- the sentence again for a merged permanent, so the name is the
  -- leaving permanent's components rather than meld's.
  OrderComponentCards :: Decider.Decider -> PlayerId.PlayerId -> Zone.Zone -> [PrintingId.PrintingId] -> Prompt [Natural.Natural]
  -- | CR 123.5c: which of the objects a melded or merged permanent becomes in a
  -- public zone keeps its stickers, by index; an index past the end reads as
  -- the first.
  ChooseStickerKeeper :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty PrintingId.PrintingId -> Prompt Natural.Natural
  -- | The relative order of a per-object batch over one player's objects, a
  -- permutation of the indices; the chooser is CR 608.2f's resolving
  -- controller, CR 701.44d's exploring seat, or CR 707.10d's copying
  -- controller. Groups are asked in APNAP order (CR 101.4), each for two or
  -- more members, and only where the order is observable.
  OrderForEach :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> [Recipient.Recipient] -> Prompt [Natural.Natural]
  -- | CR 608.2d: the members a per-member loop swept that its body then runs
  -- for, as many as the Parun.Types.LoopMembers allows: any number (asked at one
  -- candidate, skipped at zero) or one (asked at two or more). ChooseAnyNumber's
  -- shape over the loop's own member type. Answers as
  -- Response.ChoseLoopMembers.
  ChooseLoopMembers :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> LoopMembers.LoopMembers -> [Recipient.Recipient] -> Prompt (Set.Set Recipient.Recipient)
  -- | CR 608.2d: whether an Effect.Repeat runs its body again, or an until-loss
  -- FlipCoin that may stop flips again; the Natural is how many times it has
  -- run or been won, so two asks of one loop differ. Answers as
  -- Response.ChoseRepeat.
  ChooseRepeat :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 615.5 / 608.2d: whether a shield's optional additional effect, whose
  -- source the ObjectId names, runs for the damage it prevented from the sources
  -- the set names, the Natural being that amount. Elided where
  -- Parun.Engine.Resolve.Common.clauseIsImpossible leaves nothing to choose.
  -- Answers as Response.ChosePreventionRider.
  ChoosePreventionRider :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> Set.Set ObjectId.ObjectId -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 615.1a / 614.9: whether an optional prevention ("you may prevent",
  -- Battletide Alchemist) or redirection (Blood of the Martyr) whose source is
  -- the first ObjectId applies to the damage the source the second names would
  -- deal the Recipient, the Natural being that amount. Not asked of a redirection CR 614.9
  -- makes do nothing (Replacement.inertRedirect); otherwise never elided, ChooseDredge's reason. Answers as
  -- Response.ChosePrevention.
  ChoosePrevention :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> Recipient.Recipient -> Natural.Natural -> Prompt OptionalDecision.OptionalDecision
  -- | CR 613.7m: the relative order of the timestamps one player's objects
  -- receive at one moment, first named stamped earlier; asked by
  -- Parun.Engine.Restamp.order, per group in APNAP order, for two or more not
  -- all interchangeable. CR 713.8b / 731.3b ask it of the exiler instead
  -- (Parun.Engine.Restamp.orderFor).
  OrderTimestamps :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 605.3, which fixes no order: the order one player activates a batch of
  -- mana abilities in when an effect has them activate several at once (Drain
  -- Power), first named activated first; asked by
  -- Parun.Engine.Resolve.Arms.Damage's ActivateManaAbilities arm, per seat in
  -- APNAP order (CR 101.4), for two or more permanents.
  OrderManaActivations :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 616.1 / 101.4c: the order one player's permanents entering the
  -- battlefield in one event apply their as-enters replacements in, first named
  -- first; asked by Parun.Engine.Event.Record.orderEntries.
  OrderEntries :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Prompt [Natural.Natural]
  -- | CR 315.5a: which of the hands a player drew as the game began they keep,
  -- by index, the rest being shuffled into their library; asked by
  -- Parun.Engine.Mulligan.additionalHands before any mulligan, of a player
  -- who drew more than one.
  KeepHand :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty [ObjectId.ObjectId] -> Prompt Natural.Natural
  -- | CR 103.5: whether the player takes a mulligan, once per round in turn
  -- order until they keep; the offer carries what a player at a table sees.
  DeclareMulligan :: Decider.Decider -> PlayerId.PlayerId -> MulliganOffer.MulliganOffer -> Prompt MulliganDecision.MulliganDecision
  -- | CR 103.5: which `count` cards of the redrawn hand go to the bottom of the
  -- library, ordered; asked only at two or more cards.
  Bottom :: Decider.Decider -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Natural -> Prompt [ObjectId.ObjectId]
  -- | CR 103.5b: an action a card lets a player take "any time they could
  -- mulligan", offered before each DeclareMulligan and after each action
  -- taken; Nothing declines.
  MulliganAction :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  -- | CR 103.6: an opening-hand action once mulligans are complete, offered in
  -- turn order until the player declines; a card acted on is not offered again
  -- (CR 103.6b, Parun.Types.HandWindowCap), and each action's own condition
  -- narrows the list.
  OpeningHandAction :: Decider.Decider -> PlayerId.PlayerId -> [(ObjectId.ObjectId, HandActionIndex.HandActionIndex)] -> Prompt (Maybe (ObjectId.ObjectId, HandActionIndex.HandActionIndex))
  -- | CR 603.5 / 608.2d: whether the named player exercises a printed "may",
  -- on the clause the ModeIndex and ClauseIndex name (CR 608.2e), asked of
  -- each player it covers in APNAP order. Elided where the clause is inert
  -- (Parun.Engine.Resolve.clauseIsInert) and where CR 608.2d leaves nothing to
  -- choose because its instructions cannot be carried out at all
  -- (Parun.Engine.Resolve.Common.clauseIsImpossible), both off the effects'
  -- classification. The Seq is the answers the players before this one already
  -- gave (CR 101.4b).
  ChooseOptional :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> Seq.Seq (PlayerId.PlayerId, OptionalDecision.OptionalDecision) -> Prompt OptionalDecision.OptionalDecision
  -- | CR 608.2d's "or": which of a mode's mutually exclusive clauses happens,
  -- announced at resolution once per group, chooser
  -- (Parun.Types.OrElse.chooser) and member, before ChooseOptional. Carries only the
  -- branches CR 608.2d leaves to choose, and is elided where one or none
  -- survives that filter (Parun.Engine.Resolve.chosenBranch) -- except a CR
  -- 701.55a villainous choice (Parun.Types.OrElse.villainous), where rule 701.55b
  -- puts both branches and elides nothing and rule 701.55d puts this question to
  -- one seat at a time, its answer performed before the next seat is asked
  -- (Parun.Engine.Resolve.villainousPass). Not ChooseModes, which CR 700.2 fixes
  -- at cast. The Seq is the branches the choosers before this one already
  -- announced, each with the objects a later player knows they chose for it (CR
  -- 101.4b). The Bool offers "neither" (Nothing) where every
  -- branch carries a decline of its own (CR 603.5, CR 118.12), so the one
  -- answer settles all three outcomes (Parun.Engine.Resolve.chosenBranch). The
  -- Recipient is the member a choice made per member is for (CR 608.2f,
  -- Parun.Types.OrElse.forEach).
  ChooseClause :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> Maybe Recipient.Recipient -> NonEmpty.NonEmpty ClauseIndex.ClauseIndex -> Bool -> Seq.Seq (PlayerId.PlayerId, Maybe ClauseIndex.ClauseIndex, Set.Set ObjectId.ObjectId) -> Prompt (Maybe ClauseIndex.ClauseIndex)
  -- | CR 608.2g: whether the player casts the card a resolving effect allows
  -- them to (CR 310.12b), the CardName being the half CR 712.8a puts on the
  -- stack and the Facing how it is cast (CR 708.4); never elided, and not raised
  -- for CR 608.2g's "instructs".
  OfferedCast :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Facing.Facing -> Prompt OptionalDecision.OptionalDecision
  -- | CR 111.1 / 707.2: whether the player creates a token that's a copy of the
  -- card a resolving effect copied outside the game (Maelstrom Archangel
  -- Avatar's "you may create a token that's a copy of that card"), the ObjectId
  -- that copy; never elided.
  OfferedTokenCopy :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> Prompt OptionalDecision.OptionalDecision
  -- | CR 601.3 / 709.3 / 712.8b / 716.3: WHICH CAST an OfferedCast makes, from
  -- those Cast.castableWhenOffered admits; asked before the "may".
  --
  -- An object, a name AND a facing (CR 702.37c, 702.168b) per option, because
  -- CR 601.3's offer ranges over a set
  -- of cards (Shell of the Last Kappa's exiled pile) as readily as over the
  -- halves of one (CR 709.3), and one prompt has to carry both -- a card with two
  -- castable halves contributes two options naming the same object. Elided when
  -- only one survives the gate.
  ChooseOfferedCastSpell :: Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty (ObjectId.ObjectId, CardName.CardName, Facing.Facing) -> Prompt (ObjectId.ObjectId, CardName.CardName, Facing.Facing)
  -- | CR 702.94a / 121.9: whether the drawn card is revealed for miracle, the
  -- cast being OfferedCast's separate "may"; asked once per miracle ability,
  -- named by its cost, until one is taken (CR 702.94b).
  OfferedMiracleReveal :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> CardName.CardName -> KeywordCost.KeywordCost Keyword.Keyword -> Prompt OptionalDecision.OptionalDecision
  -- | CR 701.25b / 701.38d / 121.9: whether the player takes up the "may" grant
  -- the permanent's static ability gives them -- a surveil's extra cards, a
  -- vote's extra ballots, God-Eternal Kefnet's reveal of the card just drawn;
  -- asked once per such ability, unless a surveil or vote has nothing it could
  -- add. CR 611.2a: also whether the spell being cast uses up a one-shot row's
  -- (North Star's "for one spell this turn").
  OfferedExtra :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerEffect.PlayerEffect -> Prompt OptionalDecision.OptionalDecision
  -- | CR 118.12 / 118.12a: whether the named player -- the one the effects are
  -- aimed at, not the resolving controller -- pays the cost a resolving object
  -- offers, once per payment in APNAP order; also a draw replacement's offer
  -- (PayOffer.InsteadOfDraw, CR 614.6) and a combat toll's
  -- (PayOffer.CombatToll, per charge). Not asked where CR 118.3 leaves
  -- only declining, nor for CR 118.12's mandatory limb
  -- (Parun.Types.PayObligation). Parun.ResolveSpec's PayGate group fails if this
  -- prompt is raised there. The Seq is what the payers before this one answered
  -- to the same offer, with the option and objects each paid with (CR 101.4b).
  ChooseToPay :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> PayOffer.PayOffer -> Cost.Cost Keyword.Keyword -> Seq.Seq (PlayerId.PlayerId, PayerAnswer.PayerAnswer) -> Prompt PaymentDecision.PaymentDecision
  -- | CR 601.2b: whether 2 life or mana pays each Phyrexian symbol, one prompt
  -- per symbol in printed order at CR 118.13's moments and for a combat toll
  -- (Parun.Engine.Cost.announceToll); a hybrid Phyrexian symbol (CR 107.4f)
  -- then asks AnnounceHybridHalf. Elided when only one route is payable. Also CR
  -- 601.2h, a plain colored symbol K'rrik, Son of Yawgmoth lets 2 life pay for,
  -- asked once the mana window has shut.
  AnnouncePhyrexianPayment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty PhyrexianPayment.PhyrexianPayment -> Prompt PhyrexianPayment.PhyrexianPayment
  -- | CR 601.2b: the nonhybrid equivalent for CR 107.4e's monocolored hybrid
  -- ({2\/R}); AnnouncePhyrexianPayment's contract and elision.
  AnnounceHybridPayment :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaType.ManaType -> NonEmpty.NonEmpty HybridPayment.HybridPayment -> Prompt HybridPayment.HybridPayment
  -- | CR 601.2b: which mana type CR 107.4e's colour\/colour hybrid ({G\/U})
  -- takes; AnnouncePhyrexianPayment's contract, elided when only one half is
  -- payable and for the degenerate `Hybrid t t`.
  --
  -- Both halves spend one mana, so this never changes CR 601.2f's total. What
  -- it changes is WHICH unit of an oversupplied pool is consumed, and so what
  -- floats -- proven by Parun.ManaSpec's "CR 601.2b whichever half of {G\/U} is
  -- announced, the OTHER floats" Gyre Engineer case.
  AnnounceHybridHalf :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty ManaType.ManaType -> Prompt ManaType.ManaType
  -- | CR 118.7e / 106.8: which half of a hybrid symbol a cost reduction is
  -- applied as at CR 601.2f, or an effect adds, answered with the resulting
  -- symbol; not filtered by payability, and elided only for the degenerate
  -- `Hybrid t t`.
  ChooseHybridHalf :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> ManaSymbol.ManaSymbol -> NonEmpty.NonEmpty ManaSymbol.ManaSymbol -> Prompt ManaSymbol.ManaSymbol
  -- | CR 601.2f / 601.2h: which of the totals the cost reductions' orders, and
  -- a confined X's ways to be spent (Emblazoned Golem's colors), reach the payer
  -- takes, cheapest first (Parun.Engine.CostAdjustments.applyAdjustments); raised
  -- only where two totals differ, and not filtered by payability.
  ChooseReducedCost :: Decider.Decider -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaCost.ManaCost -> Prompt ManaCost.ManaCost
