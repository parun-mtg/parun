{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | The policies answering the prompts of the search bot's playouts
-- (Parun.Play.Search).
module Parun.Play.Search.Policy where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Card as Engine.Card
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Game as Engine.Game
import qualified Parun.Engine.Modal as Engine.Modal
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Target as Target
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Game as Game
import qualified Parun.Play.Generator as Generator
import qualified Parun.Play.Polarity as Polarity
import qualified Parun.Play.Search.Choices as Choices
import qualified Parun.Play.Search.Step as Step
import qualified Parun.Play.Tactics as Tactics
import qualified Parun.Registry as Registry
import qualified Parun.Types.Action as Action
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Playout as Playout
import qualified Parun.Types.Polarity as Polarity.Type
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Visibility as Visibility

-- | The budget's 'Playout.Playout' policy.
policyOf :: (Monad m) => Registry.Registry m -> SearchBudget.SearchBudget -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
policyOf registry budget = case SearchBudget.playout budget of
  Playout.Random -> Game.bot registry
  Playout.Greedy -> greedy registry
  Playout.Polar -> polar registry
  Playout.Classified -> classified registry
  Playout.Tactical -> tactical registry

-- | The greedy playout policy, cheap enough to answer every prompt of every
-- playout: a land played where one may be, else a permanent spell cast, else
-- another action or a pass ('greedyAction'). Every other prompt is the random
-- bot's (Game.bot), targets included. It reads only its own menu and the card
-- types of the cards on it.
greedy :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
greedy registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> greedyAction pid (Asked.game asked) menu
  _ -> Answerer.unwrap (Game.bot registry) asked

-- | The greedy policy choosing targets by polarity: each slot's targets chosen by the
-- polarity of the effects naming it ('polarTargets'), its priority decisions
-- the greedy policy's ('greedyAction'). It reads effects' classification
-- (Parun.Play.Polarity), never their identity. Its modes and payments are
-- the random bot's ('classified' chooses them).
polar :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
polar registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> greedyAction pid (Asked.game asked) menu
  Prompt.ChooseTargets _ chooser oid slots -> polarTargets chooser (leaning oid (Choices.stackEffects oid (Asked.game asked)) (Asked.game asked)) (Asked.game asked) slots
  _ -> Answerer.unwrap (Game.bot registry) asked

-- | The polar policy, its modes, its resolution payments and its targets chosen
-- by classification: modes by 'classifiedModes', a CR 118.12 offer at a clause
-- by 'classifiedPayment', and targets by the polarity of the chosen modes'
-- effects alone ('Choices.chosenEffects'). Every other prompt, and a mode or
-- payment no classification separates, is the polar policy's.
classified :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
classified registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseModes _ chooser oid legal selection
    | Just best <- NonEmpty.nonEmpty (classifiedModes chooser oid (Asked.game asked) legal selection) -> Generator.pick best
  Prompt.ChooseToPay _ payer oid (PayOffer.AtClause mode clause) cost _
    | Just decision <- classifiedPayment payer oid mode clause cost (Asked.game asked) -> pure decision
  Prompt.ChooseTargets _ chooser oid slots -> polarTargets chooser (leaning oid (Choices.chosenEffects oid (Asked.game asked)) (Asked.game asked)) (Asked.game asked) slots
  _ -> Answerer.unwrap (polar registry) asked

-- | Of CR 700.2's selections over the `legal` modes, those scoring highest
-- for `chooser`, lowest where another player chooses for the object's
-- controller (CR 700.2e). A mode scores a point for each slot whose polarity
-- (over that mode's effects) some legal recipient is favoured by, from the
-- controller's side ('favouredBy'), and loses one for each polar slot none
-- is; a selection is the sum of its modes'.
classifiedModes :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Set.Set ModeIndex.ModeIndex -> ModeSelection.ModeSelection -> [Seq.Seq ModeIndex.ModeIndex]
classifiedModes chooser oid gs legal selection =
  let (kind, modals) = Choices.stackModals oid gs
      controller = Maybe.fromMaybe chooser (Projection.View.controllerOf oid gs)
      sign = if controller == chooser then 1 else -1
      slotScore effects (slot, targetSlot) = case Polarity.slotPolarity slot effects of
        Nothing -> 0
        Just polarity
          | Foldable.any (favouredBy controller gs polarity) (Target.legalRecipients kind (Just controller) oid targetSlot gs) -> 1
          | otherwise -> -1 :: Integer
      modeScore idx =
        Foldable.sum
          ( do
              modal <- modals
              mode <- Foldable.toList (Engine.Modal.modeAtIndex idx modal)
              pure (Foldable.sum (fmap (slotScore (Mode.allEffects mode)) (Map.toList (Mode.targetSlots mode))))
          )
      scored = fmap (\modes -> (sign * Foldable.sum (fmap modeScore modes), modes)) (Engine.Modal.selections legal selection)
   in case NonEmpty.nonEmpty scored of
        Nothing -> []
        Just some ->
          let top = Foldable.maximum (fmap fst some)
           in fmap snd (filter (\(worth, _) -> worth == top) scored)

-- | Whether `payer` takes the CR 118.12 offer the resolving `oid` makes at
-- `clause` of `mode`, Nothing where the classification does not separate the
-- answers. Each recipient bound to a polar slot of a clause the offer gates
-- (its own, and those naming it as `PayGate.offeredAt`) counts toward the
-- payer where its effect helps the payer's side or harms another's
-- ('favouredBy'), against them where the reverse; paying is worth what the
-- IfPaid clauses count less what the others do. Where that is nothing, `payer`
-- pays a `cost` of mana alone their own spell or ability asks.
classifiedPayment :: PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> Cost.Cost Keyword.Keyword -> GameState.GameState -> Maybe PaymentDecision.PaymentDecision
classifiedPayment payer oid mode clause cost gs =
  let gated =
        do
          modal <- snd (Choices.stackModals oid gs)
          m <- Foldable.toList (Engine.Modal.resolvingModeAt mode modal)
          (i, c) <- zip [0 ..] (Foldable.toList (Mode.clauses m))
          Just gate <- [Clause.payGate c]
          Monad.guard (Maybe.fromMaybe (ClauseIndex.MkClauseIndex i) (PayGate.offeredAt gate) == clause)
          pure (PayGate.branch gate, Foldable.toList (Clause.effects c))
      paying = Foldable.sum (fmap (\(branch, effects) -> (case branch of PayBranch.IfPaid _ -> 1; _ -> -1) * boon payer oid effects gs) gated)
   in case compare paying 0 of
        GT -> Just PaymentDecision.Pays
        LT -> Just PaymentDecision.Declines
        EQ
          | Foldable.null (Cost.components cost) && Projection.View.controllerOf oid gs == Just payer -> Just PaymentDecision.Pays
          | otherwise -> Nothing

-- | What `effects` of the stack object `oid` do for `player`: a point for each
-- recipient bound to a polar slot that they help on `player`'s side or harm on
-- another's ('favouredBy'), less one for each the reverse.
boon :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> GameState.GameState -> Integer
boon player oid effects gs =
  Foldable.sum
    ( do
        (slot, recipients) <- Map.toList (Projection.View.targetSlotsOfStackObject gs oid)
        Just polarity <- [Polarity.slotPolarity slot effects]
        recipient <- Set.toList recipients
        pure $ case recipientSide gs recipient of
          Nothing -> 0
          Just _ -> if favouredBy player gs polarity recipient then 1 else -1
    )

-- | The classified policy with rules of thumb (Parun.Play.Tactics) for combat,
-- for what to discard, keep, sacrifice and take, and for the colour or subtype
-- to choose; its targets ranked
-- ('tacticalTargets') and what it deals them divided ('tacticalDivision'), the
-- permanents an effect has it choose by polarity ('tacticalPermanent'), its
-- spells cast dearest first ('tacticalAction') and
-- its own "may"s taken ('willingly'). Every prompt none of these answers is
-- the classified policy's.
tactical :: (Monad m) => Registry.Registry m -> Answerer.Answerer (Asked.Asked GameState.GameState) (Game.Play m)
tactical registry = Answerer.MkAnswerer $ \asked -> case Asked.prompt asked of
  Prompt.ChooseAction _ pid menu -> tacticalAction pid (Asked.game asked) menu
  Prompt.ChooseTargets _ chooser oid slots ->
    let effects = Choices.chosenEffects oid (Asked.game asked)
     in tacticalTargets chooser effects (leaning oid effects (Asked.game asked)) (Asked.game asked) slots
  Prompt.ChooseDivision _ chooser oid dividing targets
    | Just total <- case dividing of
        Dividing.Total total -> Just total
        -- All it may.
        Dividing.UpTo total -> Just total
        Dividing.Parts _ -> Nothing,
      Just division <- tacticalDivision chooser oid total targets (Asked.game asked) ->
        pure division
  Prompt.ChoosePermanent _ pid source candidates _ kind
    | Just chosen <- tacticalPermanent pid source candidates kind (Asked.game asked) -> pure chosen
  Prompt.ChooseOptional _ pid oid mode clause _ -> willingly pid oid mode clause (Asked.game asked)
  Prompt.OfferedCast {} -> mostly OptionalDecision.Exercises OptionalDecision.Declines
  Prompt.OfferedMiracleReveal {} -> mostly OptionalDecision.Exercises OptionalDecision.Declines
  Prompt.OfferedTokenCopy {} -> mostly OptionalDecision.Exercises OptionalDecision.Declines
  _
    | Just answer <- Tactics.judged asked -> pure answer
    | otherwise -> Answerer.unwrap (classified registry) asked

-- | The first answer nine times in ten, else the second, so a loop either
-- keeps going ends.
mostly :: (Monad m) => a -> a -> State.StateT Generator.Type.Generator m a
mostly usual other = fmap (\n -> if n == 0 then other else usual) (Generator.between 0 9)

-- | A printed "may" (CR 603.5): declined where the clause's effects harm its
-- chooser's side ('boon'), mostly taken where they help it or the chooser
-- controls the object offering it, else either.
willingly :: (Monad m) => PlayerId.PlayerId -> ObjectId.ObjectId -> ModeIndex.ModeIndex -> ClauseIndex.ClauseIndex -> GameState.GameState -> State.StateT Generator.Type.Generator m OptionalDecision.OptionalDecision
willingly pid oid mode (ClauseIndex.MkClauseIndex clause) gs =
  let effects =
        do
          modal <- snd (Choices.stackModals oid gs)
          m <- Foldable.toList (Engine.Modal.resolvingModeAt mode modal)
          c <- Foldable.toList (Seq.lookup (Natural.toIntSaturating clause) (Mode.clauses m))
          Foldable.toList (Clause.effects c)
   in case compare (boon pid oid effects gs) 0 of
        LT -> pure OptionalDecision.Declines
        EQ | Projection.View.controllerOf oid gs /= Just pid -> Generator.pick (OptionalDecision.Exercises :| [OptionalDecision.Declines])
        _ -> mostly OptionalDecision.Exercises OptionalDecision.Declines

-- | 'greedyAction', the permanent spell of the highest mana value cast first,
-- and no Aura with nothing on the battlefield it would favour
-- (Polarity.enchantPolarity).
tacticalAction :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> State.StateT Generator.Type.Generator m Action.Action
tacticalAction pid gs menu =
  let creatures = filter (\oid -> Set.member CardType.Creature (ProjectedCharacteristics.cardTypes (Projection.project oid gs))) (Set.toList (GameState.battlefield gs))
      idling action = case action of
        Action.Cast oid _ _
          | Just polarity <- Polarity.enchantPolarity =<< Engine.Game.faceOf oid gs -> not (Foldable.any (favouredBy pid gs polarity . Recipient.ToCreature) creatures)
        _ -> False
      sensible = filter (not . idling) menu
      costing action = case action of
        Action.Cast oid _ _ -> let pc = Projection.project oid gs in if Foldable.any Engine.Card.isPermanentType (ProjectedCharacteristics.cardTypes pc) then ProjectedCharacteristics.manaValue pc else Nothing
        _ -> Nothing
      dearest = Foldable.maximum (Nothing : fmap costing sensible)
      narrowed = filter (\action -> let cost = costing action in Maybe.isNothing cost || cost == dearest) sensible
   in -- A land is played whatever else is offered, so nothing is judged then.
      maybe (greedyAction pid gs narrowed) Generator.pick (landPlays menu)

-- | The land plays of a priority menu (CR 305.1), which stand together, first
-- after the pass (Engine.Action.legalMenu): read no further than the action
-- after them, the rest of the menu being lazy and dear.
landPlays :: [Action.Action] -> Maybe (NonEmpty.NonEmpty Action.Action)
landPlays =
  let isPlay action = case action of
        Action.Play {} -> True
        _ -> False
   in NonEmpty.nonEmpty . takeWhile isPlay . dropWhile (not . isPlay)

-- | A priority decision: a land play (CR 305.1) at random where the menu
-- offers one, else a cast (CR 601) of a card with a permanent type (CR
-- 110.4), else one of the other 'Choices.options' or a pass, each equally likely.
-- The menu offers only what may be afforded (Engine.Cast.castableSpells).
-- Another spell waits for the random pick, cast at its first chance being
-- worse with polar targets (Playout.Polar) as well as random ones.
greedyAction :: (Monad m) => PlayerId.PlayerId -> GameState.GameState -> [Action.Action] -> State.StateT Generator.Type.Generator m Action.Action
greedyAction pid gs menu =
  let permanent oid = Foldable.any Engine.Card.isPermanentType (ProjectedCharacteristics.cardTypes (Projection.project oid gs))
      casts = do
        action@(Action.Cast oid _ _) <- menu
        Monad.guard (permanent oid)
        pure action
      rest = filter (\action -> Foldable.notElem action (Action.Pass : casts)) (Choices.options Visibility.Visible pid gs menu)
   in case (landPlays menu, NonEmpty.nonEmpty casts) of
        (Just some, _) -> Generator.pick some
        (_, Just some) -> Generator.pick some
        _ -> Generator.pick (Action.Pass :| rest)

-- | CR 601.2c's targets for `chooser`, each slot's drawn first from the
-- recipients on the side its polarity favours (`leans`, 'favouredBy'): an opponent or what an opponent controls where the slot's
-- effect harms, `chooser` or what they control where it helps. The rest of a
-- slot's count, and a slot with no polarity, is drawn at random from the
-- other recipients.
polarTargets :: (Monad m) => PlayerId.PlayerId -> (SlotName.SlotName -> Maybe Polarity.Type.Polarity) -> GameState.GameState -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> State.StateT Generator.Type.Generator m (Map.Map SlotName.SlotName (Set.Set Recipient.Recipient))
polarTargets chooser leans gs =
  let choose slot (count, legal) = do
        let polarity = leans slot
            (first, second) = List.partition (\recipient -> Foldable.any (\p -> favouredBy chooser gs p recipient) polarity) (Set.toList legal)
        ahead <- Generator.shuffle first
        behind <- Generator.shuffle second
        pure (Set.fromList (List.genericTake count (ahead <> behind)))
   in Map.traverseWithKey choose

-- | The polarity of a slot of the stack object `oid`: an Aura's enchant
-- slot's (CR 303.4a) by Polarity.enchantPolarity, any other's by
-- Polarity.slotPolarity over `effects`.
leaning :: ObjectId.ObjectId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> GameState.GameState -> SlotName.SlotName -> Maybe Polarity.Type.Polarity
leaning oid effects gs slot
  | slot == Engine.Card.enchantSlot = Polarity.enchantPolarity =<< Projection.View.spellFaceOf oid gs
  | otherwise = Polarity.slotPolarity slot effects

-- | CR 601.2c's targets for `chooser`, each slot's side chosen as
-- 'polarTargets' chooses it and the recipients there ranked: what an effect
-- harms, a creature its damage destroys or any other permanent by
-- Tactics.worthOf, a player its damage kills first, else below a creature
-- worth more than the damage; what it helps, by worth. On the side it does not
-- favour the least worth is taken. A slot with no polarity is drawn at random.
tacticalTargets :: (Monad m) => PlayerId.PlayerId -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> (SlotName.SlotName -> Maybe Polarity.Type.Polarity) -> GameState.GameState -> Map.Map SlotName.SlotName (Natural.Type.Natural, Set.Set Recipient.Recipient) -> State.StateT Generator.Type.Generator m Step.Targets
tacticalTargets chooser effects leans gs =
  let choose slot (count, legal) = do
        shuffled <- Generator.shuffle (Set.toList legal)
        let damage = Polarity.damageTo slot effects
            priced recipient = case recipient of
              Recipient.ToPlayer pid
                | damage > 0 && damage >= Tactics.lifeOf pid gs -> 1000
                | otherwise -> 2 * damage
              Recipient.ToCreature oid
                | damage > 0 && toInteger (Damage.lethalRemaining gs oid) > damage -> 0
              _ -> maybe 0 (Tactics.worthOf gs) (Recipient.objectOf recipient)
            ordered = case leans slot of
              Nothing -> shuffled
              Just polarity ->
                let (first, second) = List.partition (favouredBy chooser gs polarity) shuffled
                 in List.sortOn (negate . priced) first <> List.sortOn priced second
        pure (Set.fromList (List.genericTake count ordered))
   in Map.traverseWithKey choose

-- | A total the stack object `oid` divides among targets (CR 601.2d), by the
-- polarity of the slot divided ('leaning'): a harmful one by
-- Tactics.dividedHarm, a helpful one 1 to each and the rest to `chooser`'s own
-- worth most; Nothing where the slot has none.
tacticalDivision :: PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Type.Natural -> NonEmpty.NonEmpty Recipient.Recipient -> GameState.GameState -> Maybe (Map.Map Recipient.Recipient Natural.Type.Natural)
tacticalDivision chooser oid total targets gs = do
  let slots = do
        modal <- snd (Choices.stackModals oid gs)
        mode <- Foldable.toList (Modal.modes modal)
        (slot, targetSlot) <- Map.toList (Mode.targetSlots mode)
        Monad.guard (Maybe.isJust (TargetSlot.divided targetSlot))
        pure slot
  polarity <- Foldable.asum (fmap (leaning oid (Choices.chosenEffects oid gs) gs) slots)
  let favoured = NonEmpty.filter (favouredBy chooser gs polarity) targets
      priced = maybe 0 (Tactics.worthOf gs) . Recipient.objectOf
      dearest = Foldable.maximumBy (Ord.comparing priced) (Maybe.fromMaybe targets (NonEmpty.nonEmpty favoured))
  pure $ case polarity of
    Polarity.Type.Harms -> Tactics.dividedHarm total targets favoured gs
    Polarity.Type.Helps -> Map.insertWith (+) dearest (Natural.minusSaturating total (Natural.length targets)) (Map.fromList (fmap (\target -> (target, 1)) (NonEmpty.toList targets)))

-- | The permanent `pid` picks for an effect of `source` to act on (CR 608.2d),
-- by the polarity of the counter put on it or of the resolving object's
-- effects toward such a pick (Polarity.choicePolarity): for a harmful one an
-- opponent's worth most, else their own worth least; for a helpful one the
-- reverse. With no polarity an opponent's worth most where every candidate is
-- an opponent's, else Nothing.
tacticalPermanent :: PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Maybe (CounterKind.CounterKind Keyword.Keyword) -> GameState.GameState -> Maybe ObjectId.ObjectId
tacticalPermanent pid source candidates kind gs =
  let resolving = Maybe.fromMaybe source (Maybe.listToMaybe (TurnRegisters.stack (GameState.turn gs)))
      polarity = maybe (Polarity.choicePolarity (Choices.chosenEffects resolving gs)) Polarity.counterKind kind
      (own, others) = Bifunctor.bimap NonEmpty.nonEmpty NonEmpty.nonEmpty (NonEmpty.partition (\oid -> recipientSide gs (Recipient.ToCreature oid) == Just pid) candidates)
      best = fmap (\some -> Tactics.dearest some gs)
      least = fmap (\some -> Tactics.spared source some gs)
   in case polarity of
        Just Polarity.Type.Harms -> Foldable.asum [best others, least own]
        Just Polarity.Type.Helps -> Foldable.asum [best own, least others]
        Nothing -> if Maybe.isNothing own then best others else Nothing

-- | Whether `recipient` is on the side `polarity` favours for `chooser`: an
-- opponent or what an opponent controls where it harms, `chooser` or what
-- they control where it helps ('recipientSide').
favouredBy :: PlayerId.PlayerId -> GameState.GameState -> Polarity.Type.Polarity -> Recipient.Recipient -> Bool
favouredBy chooser gs polarity recipient = case polarity of
  Polarity.Type.Harms -> maybe False (/= chooser) (recipientSide gs recipient)
  Polarity.Type.Helps -> recipientSide gs recipient == Just chooser

-- | The player `recipient` is or belongs to: a player, else an object's
-- controller, else its owner (CR 108.4a: a card with no controller is its
-- owner's).
recipientSide :: GameState.GameState -> Recipient.Recipient -> Maybe PlayerId.PlayerId
recipientSide gs recipient =
  let owned target = Foldable.asum [Projection.View.controllerOf target gs, fmap Object.owner (Engine.Game.lookupObject target gs)]
   in Foldable.asum [Recipient.playerOf recipient, owned =<< Recipient.objectOf recipient]
