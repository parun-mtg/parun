{-# LANGUAGE Safe #-}

-- Trigger events (CR 603.1, CR 603.2) as the words that open a triggered
-- ability, and the intervening "if" clauses that follow them (CR 603.4).
module Parun.Oracle.Trigger where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.AttackCompany as AttackCompany
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerTarget as AttackerTarget
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeclarationTrigger as DeclarationTrigger
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PermanentActed as PermanentActed
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PermanentActsTrigger as PermanentActsTrigger
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieTrigger as PlanarDieTrigger
import qualified Parun.Types.PlayerExpends as PlayerExpends
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.StepOrdinal as StepOrdinal
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTrait as TurnTrait
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- | A trigger event as the ability's opening words say it: "When Spark
-- enters", "At the beginning of your upkeep". Whether those words name the
-- ability's source, which the rest of the ability then calls "it" (Fire Imp),
-- and the words the rest calls each object or player the event names with
-- (CR 603.2): "defending player", "that creature".
data Event = MkEvent
  { opening :: Text.Text,
    named :: Bool,
    bound :: Map.Map SlotName.SlotName Text.Text,
    -- | The slots naming a card the ability's controller is known to own
    -- ('Target.owned').
    owned :: [SlotName.SlotName]
  }
  deriving (Eq, Show)

-- | The trigger event's wordings, given what the card calls itself and
-- whether it is a creature. "At" opens a step or phase beginning (CR
-- 603.1). Several events of the source's own read as one: "When this
-- creature enters or dies". Only the events below render yet.
event :: Target.Context -> Bool -> TriggerCondition.TriggerCondition -> [Event]
event context creature c =
  let self = Text.unpack (Target.self context)
      itself openings happens slots mine = fmap (\word -> MkEvent (Text.pack (word <> " " <> self <> " ") <> happens) True (slotted slots) mine) openings
      other happens slots = MkEvent (Text.pack happens) False (slotted slots) []
      fst3 (a, _, _) = a
      snd3 (_, b, _) = b
      thd3 (_, _, x) = x
      slotted :: [(SlotName.SlotName, String)] -> Map.Map SlotName.SlotName Text.Text
      slotted = Map.fromList . fmap (fmap Text.pack)
   in case c of
        -- One description of the creature for both: "blocks or becomes blocked by
        -- a creature" (Inferno Elemental).
        TriggerCondition.AnyOf [TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource (BlockCount.EachCreature f) PairwiseFrame.Source Batching.EachOccurrence Nothing), TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker Filter.Type.IsSource (BlockCount.EachCreature g) PairwiseFrame.Source Batching.EachOccurrence Nothing)] | f == g -> do
          (one, that) <- described context f
          itself recurring (Text.pack ("blocks or becomes blocked by " <> one)) [(thatAttacker, that), (thatBlocker, that)] []
        -- CR 701.31d: the plane's own arrival, then a step beginning: "When you
        -- planeswalk to Amy's Home and at the beginning of your upkeep".
        TriggerCondition.AnyOf [TriggerCondition.TurnedUpOffDeck ActingPermanent.Self, begins@TriggerCondition.StepBegins {}] -> do
          later <- event context creature begins
          rest <- Maybe.maybeToList (Text.stripPrefix (Text.pack "At ") (opening later))
          (when_, here) <- (,) <$> ["When", "Whenever"] <*> ["to " <> self, "to this plane", "here"]
          [later {opening = Text.pack (when_ <> " you planeswalk " <> here <> " and at ") <> rest, named = True}]
        -- CR 701.43d, after the option it is printed beside.
        TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed PermanentAction.Exert ActingPermanent.Self Nothing () Nothing (Just _)) Batching.EachOccurrence) -> [MkEvent (Text.pack "When you do") True Map.empty []]
        TriggerCondition.AnyOf cs@(_ : _ : _) -> do
          parts <- traverse (selfEvent context creature) cs
          let -- Free for events that each open "When": "When this creature
              -- enters or dies" (Ashen Rider), "Whenever" (Undercellar Myconid).
              openings = if Foldable.all ((== ["When"]) . fst3) parts then ["When", "Whenever"] else recurring
              -- Free for a one-shot event before a recurring one: "When this
              -- creature enters and whenever it attacks while saddled" (Autarch
              -- Mammoth).
              split = case parts of
                [(["When"], first, _), (later, second, _)]
                  | later /= ["When"] ->
                      [MkEvent (Text.pack ("When " <> self <> " " <> first <> " and whenever it " <> second)) True (slotted (Foldable.concatMap thd3 parts)) (Foldable.concatMap ownership cs)]
                _ -> []
          itself openings (Prose.listing "or" (fmap (Text.pack . snd3) parts)) (Foldable.concatMap thd3 parts) (Foldable.concatMap ownership cs) <> split
        _ | own@(_ : _) <- selfEvent context creature c -> do
          (openings, happens, slots) <- own
          itself openings (Text.pack happens) slots (ownership c)
        TriggerCondition.Enters t@(EntersTrigger.MkEntersTrigger (ActingPermanent.Matching f) _ _ _ _) | t == EntersTrigger.matching f -> do
          (one, that) <- described context f
          -- Free: the entrant is "it" (Aether Flash) or "that creature" (Agent's
          -- Toolkit).
          word <- ["it", that]
          subject <- andOr one
          -- Landfall is the ability word (CR 207.2c) Oracle text prints before
          -- this event and no other (Sporemound). Free for alliance: printed (EPF
          -- Point Squad) or not (Beast-Kin Ranger).
          -- Free without one: "Whenever", or "When" for a source that removes
          -- itself (Roiling Dragonstorm).
          opening' <- case one of
            "a land you control" -> ["Landfall \8212 Whenever"]
            "another creature you control" -> recurring <> ["Alliance \8212 Whenever"]
            -- Constellation (CR 207.2c) is printed on later cards (Triton
            -- Waverider) and not on older ones (Ajani's Chosen).
            "an enchantment you control" -> recurring <> ["Constellation \8212 Whenever"]
            -- Free: "When" for a source that removes itself on the first one
            -- (Flame-Kin War Scout).
            "another creature" -> recurring <> ["When"]
            _ -> recurring
          -- CR 603.6d: an entrant that is tapped as it arrives reads "enters
          -- tapped" (Amulet of Vigor), not "a tapped permanent enters".
          let (noun, verb) = case List.stripPrefix "a tapped " subject of
                Just rest -> ("a " <> rest, "enters tapped")
                Nothing -> (subject, "enters")
          [other (opening' <> " " <> noun <> " " <> verb) [(becameSlot, word)]]
        -- A disjunction with a kind described further names each kind in full and
        -- spells CR 700.4's event out where one is no creature: "another
        -- creature you control or a land you control is put into a graveyard from
        -- the battlefield" (Long Feng, Grand Secretariat).
        TriggerCondition.Leaves t@(LeavesTrigger.MkLeavesTrigger (LeavingPermanent.Matching f@(Filter.Type.And (Filter.Type.Or gs : common))) _ _ _ _ _)
          | t == LeavesTrigger.dies (LeavingPermanent.Matching f),
            Foldable.any (\g -> case g of Filter.Type.And (_ : _ : _) -> True; _ -> False) gs -> do
              ones <- traverse (\g -> fmap fst (described context (Filter.Type.And (g : common)))) gs
              [other ("Whenever " <> List.intercalate " or " ones <> " is put into a graveyard from the battlefield") [(becameSlot, "it"), (departedPermanent, "it")]]
        TriggerCondition.Leaves t@(LeavesTrigger.MkLeavesTrigger (LeavingPermanent.Matching f) _ _ _ _ _) | t == LeavesTrigger.dies (LeavingPermanent.Matching f) -> do
          (one, that) <- described context f
          word <- ["it", that, "that card"]
          -- Free: "a legendary permanent other than ~" (Yomiji, Who Bars the
          -- Way) for the source's exclusion.
          let exceptSource = do
                rest <- Maybe.maybeToList (List.stripPrefix "another " one)
                Monad.guard (Foldable.elem (Filter.Type.Not Filter.Type.IsSource) (topConjuncts f))
                pure (Text.unpack (Prose.article (Text.pack rest)) <> " " <> rest <> " other than ~")
          subject <- one : exceptSource
          -- Any permanent "dies" (CR 700.4); by template, a kind naming another
          -- card type and not creature keeps the long form (Knight of Doves). A creature takes either:
          -- "creature or artifact ... dies" (Judge Magister Gabranth), "artifact or
          -- creature ... is put into a graveyard from the battlefield" (Vat of
          -- Rebirth), "a Goblin you control is put into a graveyard from the
          -- battlefield" (Knucklebone Witch).
          -- Free: "a player's graveyard", for an effect on "that player" (Liability).
          verb <-
            if noncreature f
              then ["is put into a graveyard from the battlefield", "is put into a player's graveyard from the battlefield"]
              else ["dies", "is put into a graveyard from the battlefield"]
          -- Free: "Whenever", or "When" for a source that removes itself (The Very
          -- Soil Shall Shake).
          opening' <- recurring
          [other (opening' <> " " <> subject <> " " <> verb) [(becameSlot, word), (departedPermanent, word)]]
        TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker f BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing) -> do
          (subject, that) <- described context f
          -- Free: the attacker is "it" (Somberwald Alpha) or "that creature".
          word <- ["it", that]
          [other ("Whenever " <> subject <> " becomes blocked") [(attackingCreature, word), (thatPlayer, "defending player")]]
        TriggerCondition.Attacks (AttackTrigger.Unblocked (UnblockedTrigger.MkUnblockedTrigger f Batching.EachOccurrence)) -> do
          (subject, that) <- described context f
          word <- ["it", that]
          [other ("Whenever " <> subject <> " attacks and isn't blocked") [(attackingCreature, word), (thatPlayer, "defending player")]]
        TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching f) (Just DamageKind.Combat) recipients Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
          | [DamageRecipient.Player relation] <- Set.toList recipients -> do
              (one, that) <- described context f
              (whom, player') <- player relation
              -- Free: the damager is "it" (Stensia Masquerade) or "that creature".
              word <- ["it", that]
              to <- whom : (Monad.guard (relation == PlayerRef.Relative PlayerRelation.Opponent) *> ["one of your opponents"])
              [other ("Whenever " <> one <> " deals combat damage to " <> to) [(thatPlayer, player'), (combatDamager, word)]]
          | Set.null recipients -> do
              (one, that) <- described context f
              word <- ["it", that]
              [other ("Whenever " <> one <> " deals combat damage") [(combatDamager, word)]]
        -- A source other than this one, whatever kind of object (CR 120.3):
        -- "a source you control other than this artifact" (Talon of Pain).
        TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And fs)) Nothing recipients Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
          | [DamageRecipient.Player relation] <- Set.toList recipients,
            Foldable.elem (Filter.Type.Not Filter.Type.IsSource) fs -> do
              p <- Filter.phrase (Filter.Type.And (filter (/= Filter.Type.Not Filter.Type.IsSource) fs)) (Target.keyword context)
              one <- Filter.describe Filter.Singular (Filter.MkNoun (Text.pack "source") (Just (Text.pack "sources"))) p
              (whom, player') <- player relation
              [other ("Whenever " <> Text.unpack (Prose.article one) <> " " <> Text.unpack one <> " other than " <> Text.unpack (Target.self context) <> " deals damage to " <> whom) [(thatPlayer, player')]]
        -- Stensia's "one or more players": the first time is one occurrence however
        -- many players that damage reached.
        TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching f) Nothing recipients Comparison.AtLeast 0 False TriggerFrequency.FirstTimeEachTurn Batching.EachOccurrence False False)
          | [DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer)] <- Set.toList recipients -> do
              (one, that) <- described context f
              word <- ["it", that]
              [other ("Whenever " <> one <> " deals damage to one or more players for the first time each turn") [(combatDamager, word)]]
        -- CR 603.2c: one damage event is one source's damage to one player, all at
        -- once, so the floor reads "by a single source" (Pain Magnification).
        TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.Type.And [])) Nothing recipients Comparison.AtLeast atLeast False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
          | [DamageRecipient.Player relation] <- Set.toList recipients,
            atLeast > 0 -> do
              (whom, that) <- player relation
              [other ("Whenever " <> whom <> " is dealt " <> show atLeast <> " or more damage by a single source") [(thatPlayer, that)]]
        TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage (ActingPermanent.Matching f) kind Nothing) Batching.OneOrMore False excess 0 TriggerFrequency.EveryTime) -> do
          (one, _) <- described context f
          let kindWord k = case k of
                DamageKind.Combat -> "combat"
                DamageKind.Noncombat -> "noncombat"
              damage =
                unwords
                  ( ( do
                        Monad.guard excess
                        ["excess"]
                    )
                      <> foldMap (pure . kindWord) kind
                      <> ["damage"]
                  )
          [other ("Whenever " <> one <> " is dealt " <> damage) [(becameSlot, "it")]]
        TriggerCondition.Attacks (AttackTrigger.Declaration (DeclarationTrigger.MkDeclarationTrigger relation Nothing TriggerFrequency.EveryTime Nothing Batching.EachOccurrence)) -> do
          who <- case relation of
            PlayerRelation.You -> ["you attack"]
            PlayerRelation.Opponent -> ["an opponent attacks"]
            PlayerRelation.AnyPlayer -> ["a player attacks"]
            _ -> []
          [other ("Whenever " <> who) [(attackingPlayer, "that player")]]
        TriggerCondition.StepBegins s -> do
          when <- step s
          [other ("At the beginning of " <> when) [(thatPlayer, "that player")]]
        -- CR 601.2i: who casts the spell is its controller (CR 112.2), which the
        -- filter names among the spell's other qualities.
        TriggerCondition.SpellCast (SpellCast.MkSpellCast (ActingPermanent.Matching f) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Nothing Nothing Comparison.Exactly Nothing Copies.NoCopies Nothing False False) -> do
          let caster g = case g of
                Filter.Type.HeldBy Holder.Controller _ -> True
                _ -> False
              (casters, rest) = List.partition caster (case f of Filter.Type.And fs -> fs; _ -> [f])
          who <- case casters of
            [] -> ["a player casts"]
            [Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)] -> ["you cast"]
            [Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)] -> ["an opponent casts"]
            _ -> []
          let spell = Filter.noun (Text.pack "spell") (Just (Text.pack "spells"))
          -- A disjunction of kinds of spell shares the noun, "an instant or
          -- sorcery spell" (Young Pyromancer), unless one kind is described
          -- further: "a Doctor spell or creature spell with doctor's companion"
          -- (Rose Noble).
          p <- case rest of
            [Filter.Type.Or gs] -> do
              ps <- traverse (\g -> Filter.phrase g (Target.keyword context)) gs
              let described' q = not (Foldable.null (Filter.adjectives q) && Foldable.null (Filter.qualifiers q))
              if not (Foldable.any (Foldable.null . Filter.nouns) ps) && Foldable.any described' ps then Filter.disjunction Filter.Plain (fmap (\y -> Filter.merge y spell) ps) else fmap (\y -> Filter.merge y spell) (Filter.phrase (Filter.Type.Or gs) (Target.keyword context))
            _ -> fmap (\y -> Filter.merge y spell) (Filter.phrase (Filter.Type.And rest) (Target.keyword context))
          plain <- Filter.describe Filter.Singular Target.permanent p
          -- Free for a disjunction of colours: "a spell that's white, blue, black,
          -- or red" (Quirion Dryad).
          let coloured g = case g of
                Filter.Type.HasColor _ -> True
                _ -> False
              thats = case rest of
                [Filter.Type.Or gs] | Foldable.all coloured gs -> do
                  Just adjectives <- [Text.stripSuffix (Text.pack " spell") plain]
                  pure (Text.pack "spell that's " <> adjectives)
                _ -> []
              -- "another spell that has flash" (Slitherwisp): the article fuses with
              -- "other", and a keyword follows "that has" as well as "with".
              another = maybe plain (Text.append (Text.pack "another ")) (Text.stripPrefix (Text.pack "other ") plain)
              thatHas = case Text.Extra.breakOn (Text.pack " with ") another of
                (before, after) | not (Text.null after) -> [before <> Text.pack " that has " <> Text.drop 6 after]
                _ -> []
          one <- plain : another : thatHas <> thats
          opening' <- recurring
          -- The rest calls the spell "it" or "that spell" (Reality Is Mine to
          -- Control).
          spell' <- ["it", "that spell"]
          let articled = if Text.isPrefixOf (Text.pack "another ") one then Text.unpack one else Text.unpack (Prose.article one) <> " " <> Text.unpack one
          [other (opening' <> " " <> who <> " " <> articled) [(thatPlayer, "that player"), (castSpell, spell')]]
        -- A scheme's (CR 904.9), a phenomenon's (CR 312.5) or a plane's (CR
        -- 701.31d), which its Oracle text picks; the event names the source, which
        -- the rest calls "it" (There Is No Refuge).
        TriggerCondition.TurnedUpOffDeck ActingPermanent.Self -> do
          happens <- ["set " <> self <> " in motion", "encounter " <> self, "encounter this phenomenon", "planeswalk to " <> self, "planeswalk to this plane", "planeswalk here"]
          when_ <- ["When", "Whenever"]
          [MkEvent (Text.pack (when_ <> " you " <> happens)) True Map.empty []]
        -- CR 701.31d: "When you planeswalk away from [this plane]".
        TriggerCondition.SelfPlaneswalkedAwayFrom -> fmap (\from -> MkEvent (Text.pack ("When you planeswalk away from " <> from)) True Map.empty []) [self, "here"]
        -- CR 311.7: a plane's chaos ability. Free: "Whenever" or "When" (Bad Wolf
        -- Bay).
        TriggerCondition.ChaosEnsues -> fmap (\opening' -> other (opening' <> " chaos ensues") []) recurring
        -- CR 901.8 / 901.9: any face, a blank (Pompeii), or CR 901.8's own
        -- Planeswalker symbol. A chaos roll is printed as "chaos ensues".
        TriggerCondition.PlayerRollsPlanarDie (PlanarDieTrigger.MkPlanarDieTrigger PlayerRelation.You face) -> case face of
          Nothing -> [other "Whenever you roll the planar die" []]
          Just PlanarDieFace.Blank -> [other "Whenever you roll a blank on the planar die" []]
          Just PlanarDieFace.Planeswalker -> [other "Whenever you roll the Planeswalker symbol on the planar die" []]
          Just PlanarDieFace.Chaos -> []
        -- CR 119.3: "Whenever you gain life" (Ageless Entity), each gain on any
        -- turn; the amount is "that much" (Target.thatMuchSlot).
        TriggerCondition.LifeChanges (LifeTrigger.MkLifeTrigger LifeDirection.Gained PlayerRelation.You (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) Batching.EachOccurrence TriggerFrequency.EveryTime Nothing Nothing Nothing) -> [other "Whenever you gain life" []]
        TriggerCondition.PlayerFacesDilemma PlayerRelation.You -> [other "Whenever you face a dilemma" []]
        TriggerCondition.PlayerExpends (PlayerExpends.MkPlayerExpends PlayerRelation.You n) -> [other ("Whenever you expend " <> show n) []]
        _ -> []

-- | Whether a filter names a card type and creature is not among those it
-- names: the top-level conjuncts decide, so "a Bird" stays a creature.
noncreature :: Filter.Type.Filter keyword -> Bool
noncreature f =
  let types = do
        Filter.Type.HasCardType t <- topConjuncts f
        pure t
      -- A filter naming no card type and no subtype ("a legendary permanent
      -- other than ~", Yomiji, Who Bars the Way) may be any permanent, which
      -- Oracle text words in the long form.
      isSubtypeFilter g = case g of
        Filter.Type.HasSubtype _ -> True
        Filter.Type.Or _ -> True
        _ -> False
      anyPermanent = Foldable.null types && not (Foldable.any isSubtypeFilter (topConjuncts f))
   in (not (Foldable.null types) && Foldable.notElem CardType.Creature types) || anyPermanent

-- | A filter's conjuncts: an @And@'s members, or the filter itself.
topConjuncts :: Filter.Type.Filter keyword -> [Filter.Type.Filter keyword]
topConjuncts g = case g of
  Filter.Type.And gs -> gs
  _ -> [g]

-- | What the source's own event says after its name, the words opening it
-- ("When", or "Whenever" for one that can recur), and the words the rest
-- names the objects and players it binds with. A creature "dies"; any other
-- permanent "is put into a graveyard from the battlefield", the same event
-- (CR 700.4) in the words Oracle text keeps for it (Chromatic Star). A plural
-- name takes "die" (The Duras Sisters), "enter" (Culber and Stamets, and,
-- ending in "s", The Immortal Weapons) and "attack" (Aang and Katara).
selfEvent :: Target.Context -> Bool -> TriggerCondition.TriggerCondition -> [([String], String, [(SlotName.SlotName, String)])]
selfEvent context creature c = case c of
  TriggerCondition.Enters t
    | t == EntersTrigger.defaultValue ->
        fmap (\verb -> (["When"], verb, [])) (agreeing context "enters" "enter")
  TriggerCondition.Leaves t
    | t == LeavesTrigger.dies LeavingPermanent.Self,
      creature -> do
        verb <- ["dies", "die"]
        -- Free: "return it to its owner's hand" or "return this card to your
        -- hand" (Michelangelo, on the Scene).
        word <- ["it", "~"]
        [(["When"], verb, [(becameSlot, word)])]
    | t == LeavesTrigger.dies LeavingPermanent.Self -> [(["When"], "is put into a graveyard from the battlefield", [(becameSlot, "it")])]
    | t == LeavesTrigger.defaultValue -> [(["When"], "leaves the battlefield", [(becameSlot, "it")])]
    | t == putFromBattlefieldInto Zone.Graveyard PlayerRelation.You -> [(["When"], "is put into your graveyard from the battlefield", [(becameSlot, "it")])]
    | t == putFromBattlefieldInto Zone.Exile PlayerRelation.AnyPlayer -> [(["When"], "is put into exile from the battlefield", [(becameSlot, "it")])]
    | t == (putFromBattlefieldInto Zone.Exile PlayerRelation.AnyPlayer) {LeavesTrigger.whileActivating = Just (KeywordDesignator.OfFamily KeywordFamily.Craft)} -> [(["When"], "is exiled from the battlefield while you're activating a craft ability", [(becameSlot, "it")])]
  TriggerCondition.Attacks (AttackTrigger.Attacker (AttackerTrigger.MkAttackerTrigger creature' AttackerTarget.AnyTarget company frequency Nothing))
    | Filter.Type.IsSource <- creature', AttackCompany.AnyCompany <- company, TriggerFrequency.EveryTime <- frequency -> fmap (\verb -> (recurring, verb, [(thatPlayer, "defending player")])) (agreeing context "attacks" "attack")
    | Filter.Type.IsSource <- creature', AttackCompany.AnyCompany <- company, TriggerFrequency.FirstTimeEachTurn <- frequency -> [(recurring, "attacks for the first time each turn", [(thatPlayer, "defending player")])]
    | Filter.Type.And [Filter.Type.IsSource, Filter.Type.HasDesignation Designation.Saddled] <- creature', AttackCompany.AnyCompany <- company, TriggerFrequency.EveryTime <- frequency -> [(recurring, "attacks while saddled", [])]
    | Filter.Type.IsSource <- creature', AttackCompany.Alone AloneAmong.EveryAttacker <- company, TriggerFrequency.EveryTime <- frequency -> [(recurring, "attacks alone", [(attackingCreature, "it")])]
  TriggerCondition.Attacks (AttackTrigger.Unblocked (UnblockedTrigger.MkUnblockedTrigger Filter.Type.IsSource Batching.EachOccurrence)) -> [(recurring, "attacks and isn't blocked", [(thatPlayer, "defending player"), (attackingCreature, "it")])]
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing) -> [(recurring, "blocks", [])]
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker Filter.Type.IsSource BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing) -> [(recurring, "becomes blocked", [(thatPlayer, "defending player"), (attackingCreature, "it")])]
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.Type.IsSource (BlockCount.EachCreature f) PairwiseFrame.Source Batching.EachOccurrence Nothing) -> do
    (one, that) <- described context f
    [(recurring, "blocks " <> one, [(thatAttacker, that)])]
  TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker Filter.Type.IsSource (BlockCount.EachCreature f) PairwiseFrame.Source Batching.EachOccurrence Nothing) -> do
    (one, that) <- described context f
    [(recurring, "becomes blocked by " <> one, [(thatBlocker, that)])]
  -- Free: the ability word enrage (CR 207.2c) printed (Ripjaw Raptor) or
  -- not (Stuffy Doll).
  TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime) -> [(recurring <> ["Enrage \8212 Whenever"], "is dealt damage", [])]
  TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.FirstTimeEachTurn) -> [(recurring, "is dealt damage for the first time each turn", [])]
  TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False atLeast TriggerFrequency.EveryTime) -> [(recurring, "is dealt " <> show atLeast <> " or more damage", [])]
  TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Combat) Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime) -> [(recurring, "is dealt combat damage", [])]
  TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing recipients Comparison.AtLeast atLeast False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
    | Set.null recipients, atLeast > 0 -> [(recurring, "deals " <> show atLeast <> " or more damage", [])]
    | [DamageRecipient.Player relation] <- Set.toList recipients,
      atLeast > 0 -> do
        (whom, that) <- player relation
        [(recurring, "deals " <> show atLeast <> " or more damage to " <> whom, [(thatPlayer, that)])]
  TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self kind recipients Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
    | Set.null recipients, Nothing <- kind -> [(recurring, "deals damage", [])]
    | Set.null recipients, Just DamageKind.Combat <- kind -> [(recurring, "deals combat damage", [])]
    | [DamageRecipient.Player relation] <- Set.toList recipients,
      Just DamageKind.Combat <- kind -> do
        (whom, that) <- player relation
        [(recurring, "deals combat damage to " <> whom, [(thatPlayer, that)])]
    | [DamageRecipient.Player relation] <- Set.toList recipients,
      Nothing <- kind -> do
        (whom, that) <- player relation
        [(recurring, "deals damage to " <> whom, [(thatPlayer, that)])]
  -- CR 702.26b, CR 702.26c: "Whenever this creature phases in" (Warping Wurm).
  TriggerCondition.PermanentActs (PermanentActsTrigger.MkPermanentActsTrigger (PermanentActed.MkPermanentActed action ActingPermanent.Self Nothing () Nothing Nothing) Batching.EachOccurrence)
    | action == PermanentAction.PhaseIn -> [(recurring, "phases in", [])]
    | action == PermanentAction.PhaseOut -> [(recurring, "phases out", [])]
  _ -> []

-- | A verb for the source's name: the singular, or the plural too where the
-- name may be one.
agreeing :: Target.Context -> String -> String -> [String]
agreeing context one many =
  let plural = Text.isInfixOf (Text.pack " and ") (Target.self context) || Text.isSuffixOf (Text.pack "s") (Target.self context)
   in one : (if plural then [many] else [])

-- | The slots of the source's own event naming a card its controller is
-- known to own: what it became in "your graveyard" (CR 404.1).
ownership :: TriggerCondition.TriggerCondition -> [SlotName.SlotName]
ownership c = case c of
  TriggerCondition.Leaves t | t == putFromBattlefieldInto Zone.Graveyard PlayerRelation.You -> [becameSlot]
  _ -> []

-- | The source's own departure for one owned zone: Enigma Sphinx's "your
-- graveyard", God-Eternal Oketra's "exile".
putFromBattlefieldInto :: Zone.Zone -> PlayerRelation.PlayerRelation -> LeavesTrigger.LeavesTrigger
putFromBattlefieldInto zone owner = LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone zone owner)}

-- | Free for an event that can recur: "Whenever" (Wall of Dust) or "When"
-- (Loyal Sentry, which destroys itself).
recurring :: [String]
recurring = ["Whenever", "When"]

-- | A filter as the object an event is about, with its article ("a
-- creature", "another creature"), and the noun "that" names it by afterwards
-- ("that creature").
-- | Free: a disjunction of permanent kinds reads "or" or "and/or" (HYDRA
-- Assault Robot's "another Villain and/or artifact you control").
andOr :: String -> [String]
andOr s =
  s : (Monad.guard (List.isInfixOf " or " s) *> [Text.unpack (Text.Extra.replace (' ' :| "or ") (Text.pack " and/or ") (Text.pack s))])

described :: Target.Context -> Filter.Type.Filter Keyword.Keyword -> [(String, String)]
described context f
  -- The object the source is attached to (CR 301.5a): "equipped creature".
  | f == Filter.Type.HasAttached Filter.Type.IsSource = fmap (\h -> (Text.unpack h, Text.unpack h)) (Target.host context)
  | otherwise = do
      p <- Filter.phrase f (Target.keyword context)
      one <- Filter.describe Filter.Singular Target.permanent p
      that <- Filter.describe Filter.Singular Target.permanent p {Filter.adjectives = [], Filter.qualifiers = []}
      let article = maybe (Prose.article one <> Text.pack " " <> one) (Text.pack "another " <>) (Text.stripPrefix (Text.pack "other ") one)
      -- Free: a typed creature is "that creature" afterwards (Ogre Leadfoot's
      -- "blocked by an artifact creature, destroy that creature").
      let afterwards = Text.unpack that : (Monad.guard (Text.isSuffixOf (Text.pack " creature") that) *> ["creature"])
      fmap (\a -> (Text.unpack article, "that " <> a)) afterwards

-- | A player an event names, and what the rest calls them. Free for an
-- opponent: "that player" (Wei Night Raiders) or "that opponent" (Zhang Liao,
-- Hero of Hefei).
player :: PlayerRef.PlayerRef -> [(String, String)]
player ref = case ref of
  PlayerRef.Relative PlayerRelation.AnyPlayer -> [("a player", "that player")]
  PlayerRef.Relative PlayerRelation.Opponent -> [("an opponent", "that player"), ("an opponent", "that opponent")]
  PlayerRef.Relative PlayerRelation.You -> [("you", "that player")]
  _ -> []

-- | Whether the event is a draw step beginning, whose ability's draw comes
-- after CR 504.1's own and so is "an additional card" (Howling Mine).
drawStep :: TriggerCondition.TriggerCondition -> Bool
drawStep c = case c of
  TriggerCondition.StepBegins s -> StepBegins.phase s == Phase.Beginning BeginningStep.DrawStep
  _ -> False

-- | Which step's or phase's beginning, and in whose turns (CR 603.2b): "your
-- upkeep", "each player's upkeep", "combat on your turn", "your second main
-- phase" (CR 505.1). The end step of every turn is free: "each end step"
-- (Khabal Ghoul), "the end step" (Lightning Skelemental) or "each player's
-- end step" (Mana Cache).
step :: StepBegins.StepBegins -> [String]
step s = case (StepBegins.phase s, StepBegins.ordinal s, StepBegins.scope s) of
  (Phase.Beginning b, Nothing, scope) -> do
    name <- case b of
      BeginningStep.Upkeep -> ["upkeep"]
      BeginningStep.DrawStep -> ["draw step"]
      BeginningStep.Untap -> []
    case scope of
      TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You) -> ["your " <> name]
      -- Free: "each player's upkeep" (Elkin Lair) or "each upkeep" (Worms
      -- of the Earth).
      TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer) ->
        ["each player's " <> name] <> (Monad.guard (b == BeginningStep.Upkeep) *> ["each " <> name])
      TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent) -> ["each opponent's " <> name]
      TurnScope.PlayersTurn ref -> namedPlayers name ref
      TurnScope.FirstTurnOfGame -> []
  -- Hold the Perimeter.
  (Phase.Beginning BeginningStep.Upkeep, Just StepOrdinal.FirstOfGame, TurnScope.PlayersTurn (PlayerRef.Relative relation)) -> case relation of
    PlayerRelation.You -> ["your first upkeep"]
    PlayerRelation.AnotherPlayer -> ["each other player's first upkeep"]
    _ -> []
  -- Two Streams Facility.
  (Phase.Beginning BeginningStep.Upkeep, Just (StepOrdinal.OfTurn 1), TurnScope.FirstTurnOfGame) -> ["the first upkeep of the game"]
  (Phase.Combat CombatStep.BeginningOfCombat, Nothing, scope) -> case scope of
    TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You) -> ["combat on your turn"]
    TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer) -> ["each combat"]
    TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent) -> ["combat on each opponent's turn"]
    TurnScope.PlayersTurn _ -> []
    TurnScope.FirstTurnOfGame -> []
  (Phase.Ending EndingStep.EndStep, Nothing, scope) -> case scope of
    TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You) -> ["your end step"]
    TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer) -> ["each end step", "the end step", "each player's end step"]
    TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent) -> ["each opponent's end step"]
    TurnScope.PlayersTurn ref -> namedPlayers "end step" ref
    TurnScope.FirstTurnOfGame -> []
  (Phase.PostcombatMain, Just (StepOrdinal.OfTurn 2), TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) -> ["your second main phase"]
  (Phase.PostcombatMain, Nothing, TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) -> ["each of your postcombat main phases"]
  _ -> []

-- | A step of a named player's turn: Soul Bleed's "the upkeep of enchanted
-- creature's controller", Cursed Land's of a land, Feedback's of an enchantment
-- and Warp Artifact's of an artifact, over the source slot.
namedPlayers :: String -> PlayerRef.PlayerRef -> [String]
namedPlayers name ref = case ref of
  PlayerRef.HolderOfBound Holder.Controller Hop.Host slot | slot == Target.selfSlot -> fmap (\noun -> "the " <> name <> " of enchanted " <> noun <> "'s controller") ["creature", "land", "enchantment", "artifact"]
  _ -> []

-- | The slots Parun.Engine.Binding binds a trigger event's objects and players
-- to, which this layer cannot import.
becameSlot, thatPlayer, damagersController, handArrival, targetingObject, untappedPermanent, thatAttacker, thatBlocker, departedPermanent, tappedPermanent, combatDamager, attackingPlayer, attackingCreature, attackingCreatures, castSpell, castSpellX, thatAbility, departedCard, manaSource, formerHost :: SlotName.SlotName
becameSlot = Target.becameSlot
thatPlayer = SlotName.MkSlotName (Text.pack "thatPlayer")
damagersController = SlotName.MkSlotName (Text.pack "thatDamagersController")
targetingObject = SlotName.MkSlotName (Text.pack "thatTargetingObject")
handArrival = SlotName.MkSlotName (Text.pack "handArrival")
untappedPermanent = SlotName.MkSlotName (Text.pack "thatUntappedPermanent")
thatAttacker = SlotName.MkSlotName (Text.pack "thatAttacker")
thatBlocker = SlotName.MkSlotName (Text.pack "thatBlocker")
departedPermanent = SlotName.MkSlotName (Text.pack "thatDepartedPermanent")
tappedPermanent = SlotName.MkSlotName (Text.pack "thatTappedPermanent")
combatDamager = SlotName.MkSlotName (Text.pack "thatDamager")
attackingPlayer = SlotName.MkSlotName (Text.pack "thatAttackingPlayer")
attackingCreature = SlotName.MkSlotName (Text.pack "thatAttackingCreature")
attackingCreatures = SlotName.MkSlotName (Text.pack "thoseAttackingCreatures")
castSpell = SlotName.MkSlotName (Text.pack "thatSpell")
castSpellX = SlotName.MkSlotName (Text.pack "thatSpellsX")
thatAbility = SlotName.MkSlotName (Text.pack "thatAbility")
departedCard = SlotName.MkSlotName (Text.pack "thatDepartedCard")
manaSource = SlotName.MkSlotName (Text.pack "thatManaSource")
formerHost = SlotName.MkSlotName (Text.pack "thatFormerHost")

-- | An intervening "if" clause's condition (CR 603.4): a count of cards in
-- a hand ("you have no cards in hand"), of permanents ("you control no
-- creatures", "there are no Zombies on the battlefield"), the source's own
-- status ("this artifact is untapped"), a player's life, monarchy or attack
-- this turn, whose turn it is, whether it's day or night, or whether a player
-- has begun an extra turn.
-- Any other condition is not spelled out here.
condition :: Target.Context -> Condition.Condition -> [Text.Text]
condition context c = case c of
  Condition.Compares (Compares.MkCompares measured comparison threshold) -> case (measured, threshold) of
    (Quantity.Count n, Quantity.Literal k) | Count.aggregation n == Aggregation.Members -> counted context n comparison k
    (Quantity.LifeTotal who, Quantity.Literal k) -> do
      (subject, have) <- holder context who
      bound' <- case comparison of
        Comparison.AtLeast -> [Text.pack (show k <> " or more")]
        Comparison.AtMost -> [Text.pack (show k <> " or less")]
        Comparison.Exactly -> [Text.pack ("exactly " <> show k)]
        _ -> []
      [subject <> Text.pack " " <> have <> Text.pack " " <> bound' <> Text.pack " life"]
    (Quantity.IsMonarch (CrownHeld.MkCrownHeld crown who CrownMoment.Now), Quantity.Literal 1) | comparison == Comparison.AtLeast -> do
      (subject, have) <- holder context who
      let is = subject <> Text.pack (if subject == Text.pack "you" then "'re" else " is")
      [ case crown of
          SoleDesignation.Crown Crown.Monarch -> is <> Text.pack " the monarch"
          SoleDesignation.Crown Crown.HeadChef -> is <> Text.pack " the head chef"
          SoleDesignation.Initiative -> subject <> Text.pack " " <> have <> Text.pack " the initiative"
        ]
    -- CR 732.1, as Oracle text writes it (Wolf Strike).
    (Quantity.HasDaytime daytime, Quantity.Literal 1) | comparison == Comparison.AtLeast -> [Text.pack (if daytime == Daytime.Day then "it's day" else "it's night")]
    -- CR 102.1, as Oracle text writes it (Blood Burglar).
    (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You), Quantity.Literal 1) | comparison == Comparison.Exactly -> [Text.pack "it's your turn"]
    (Quantity.AttackersDeclaredThisTurn who, Quantity.Literal 1) | comparison == Comparison.AtLeast -> do
      (subject, _) <- holder context who
      [subject <> Text.pack " attacked this turn"]
    -- CR 119.3: "you lost life last turn" (First Response), "an opponent lost
    -- life last turn" (Feast on the Fallen).
    (Quantity.LifeChanged tally, Quantity.Literal 1) | comparison == Comparison.AtLeast -> do
      (subject, _) <- holder context (LifeTally.player tally)
      [subject <> lifeChanged tally]
    -- CR 500.7: "you haven't begun an extra turn this game".
    (Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan who, Quantity.Literal 0) | comparison == Comparison.Exactly -> do
      (subject, have) <- holder context who
      [subject <> Text.pack " " <> have <> Text.pack "n't begun an extra turn this game"]
    -- CR 103.8, as Oracle text writes it (Necropotence Avatar).
    (Quantity.TurnIs TurnTrait.FirstOfGame, Quantity.Literal 0) | comparison == Comparison.Exactly -> [Text.pack "it's not the first turn of the game"]
    _ -> []
  -- CR 500.7: a condition of yours, then "and haven't begun an extra turn this
  -- game" (H.M.S. Bounty).
  Condition.All [first, Condition.Compares (Compares.MkCompares (Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 0))] -> do
    words' <- condition context first
    Monad.guard (Text.isPrefixOf (Text.pack "you ") words')
    [words' <> Text.pack " and haven't begun an extra turn this game"]
  -- CR 500.7: "it's your first, second, or third turn of the game" (Starting
  -- Town).
  Condition.All [Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 1)), Condition.Compares (Compares.MkCompares (Quantity.TurnsBegun TurnKind.AnyTurn TurnsSince.GameBegan (PlayerRef.Relative PlayerRelation.You)) Comparison.AtMost (Quantity.Literal k))]
    | k > 0 -> do
        places <- traverse Prose.ordinal [1 .. k]
        [Text.pack "it's your " <> Prose.listing "or" places <> Text.pack " turn of the game"]
  _ -> []

-- | An intervening "if" clause's condition on the mana spent to cast the
-- source (CR 601.2h), which a triggered ability whose event named the source
-- calls "it": "{R} was spent to cast it" (Gruul Scrapper), "{W}{W}"
-- (Catharsis), and as much of one color as of any other, "at least three mana
-- of the same color was spent to cast it" (Clockwork Servant). Three or more
-- of one type ("at least three white mana"), or a spell's own condition on
-- it, is not spelled out here.
spent :: Condition.Condition -> [Text.Text]
spent c =
  let castIt = Text.pack " was spent to cast it"
      ofColor k color = Condition.Compares (Compares.MkCompares (Quantity.ManaSpent (ManaSpent.OfType (ManaType.Colored color) CostPortion.TotalCost ColorWording.Unwritten)) Comparison.AtLeast (Quantity.Literal k))
   in case c of
        Condition.Compares (Compares.MkCompares (Quantity.ManaSpent (ManaSpent.OfType t CostPortion.TotalCost ColorWording.Unwritten)) Comparison.AtLeast (Quantity.Literal k))
          | Foldable.elem k [1, 2] -> [Text.replicate (Integer.toIntSaturating k) (Cost.braced (Cost.manaType t)) <> castIt]
        Condition.Any cs@(Condition.Compares (Compares.MkCompares _ _ (Quantity.Literal k)) : _)
          | k > 1,
            List.sort cs == List.sort (fmap (ofColor k) Color.five) ->
              [Text.pack "at least " <> Prose.cardinal k <> Text.pack " mana of the same color" <> castIt]
        _ -> []

-- | The condition holding exactly when this one fails, where the DSL can say
-- it: a count of at least k and one of at most k - 1, either way, and a count
-- of exactly zero and one of at least one, whether it is a player's turn, and
-- a disjunction of those as the conjunction of their complements. An "unless"
-- (CR 614.1d's "enters tapped unless ...") is held as the condition under
-- which its rewrite applies, so the words name this one's complement.
unless :: Condition.Condition -> Maybe Condition.Condition
unless c = case c of
  Condition.Compares (Compares.MkCompares measured Comparison.AtLeast (Quantity.Literal k))
    | k > 0 -> Just (Condition.Compares (Compares.MkCompares measured Comparison.AtMost (Quantity.Literal (k - 1))))
  Condition.Compares (Compares.MkCompares measured Comparison.AtMost (Quantity.Literal k))
    | k >= 0 -> Just (Condition.Compares (Compares.MkCompares measured Comparison.AtLeast (Quantity.Literal (k + 1))))
  Condition.Compares (Compares.MkCompares measured@(Quantity.Count _) Comparison.Exactly (Quantity.Literal 0)) ->
    Just (Condition.Compares (Compares.MkCompares measured Comparison.AtLeast (Quantity.Literal 1)))
  Condition.Compares (Compares.MkCompares measured@(Quantity.IsActivePlayer _) Comparison.Exactly (Quantity.Literal 0)) ->
    Just (Condition.Compares (Compares.MkCompares measured Comparison.Exactly (Quantity.Literal 1)))
  Condition.Compares (Compares.MkCompares measured@(Quantity.IsActivePlayer _) Comparison.Exactly (Quantity.Literal 1)) ->
    Just (Condition.Compares (Compares.MkCompares measured Comparison.Exactly (Quantity.Literal 0)))
  Condition.Any cs -> fmap Condition.All (traverse unless cs)
  _ -> Nothing

-- | A life tally's predicate after its subject: " lost life last turn".
lifeChanged :: LifeTally.LifeTally -> Text.Text
lifeChanged tally =
  let verb = case LifeTally.direction tally of
        LifeDirection.Gained -> "gained"
        LifeDirection.Lost -> "lost"
      which = case LifeTally.turn tally of
        WhichTurn.ThisTurn -> "this turn"
        WhichTurn.LastTurn -> "last turn"
        WhichTurn.SinceOwnLastTurn -> "since your last turn"
        WhichTurn.TheirLastTurn -> "during their last turn"
        WhichTurn.ThisGame -> "this game"
   in Text.pack (" " <> verb <> " life " <> which)

-- | The ability word (CR 207.2c) Oracle text may print before an ability
-- whose condition this is. Free: hellbent, for one, is printed (Slaughterhouse
-- Bouncer) or not (Academy at Tolaria West).
abilityWord :: Text.Text -> [Text.Text]
abilityWord words' =
  [Text.empty]
    <> ( do
           Monad.guard (words' == Text.pack "you have no cards in hand")
           [Text.pack "Hellbent \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "you attacked this turn")
           [Text.pack "Raid \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "there are seven or more cards in your graveyard")
           [Text.pack "Threshold \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "there are two or more instant and/or sorcery cards in your graveyard")
           [Text.pack "Spell mastery \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "you have 5 or less life")
           [Text.pack "Fateful hour \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "you gained life this turn")
           [Text.pack "Infusion \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "you control three or more artifacts")
           [Text.pack "Metalcraft \8212 "]
       )
    <> ( do
           Monad.guard (words' == Text.pack "at least three mana of the same color was spent to cast it")
           [Text.pack "Adamant \8212 "]
       )
    <> ( do
           Monad.guard (Text.isSuffixOf (Text.pack " is tapped") words')
           [Text.pack "Survival \8212 "]
       )
    <> fmap (\n -> Text.pack "Descend " <> Text.pack (show n) <> Text.pack " \8212 ") (filter (\n -> words' == Text.pack "there are " <> Prose.cardinal (toInteger n) <> Text.pack " or more permanent cards in your graveyard") [4 :: Int, 8])

-- | The ability word (CR 207.2c) Oracle text may print before an ability
-- this event opens. Free for alliance: printed (Raphael, Tough Turtle) or not
-- (Corpse Knight). Free for survival: printed (Glimmer Seeker). Free for
-- constellation: printed (Pious Wayfarer) or not (Goldenhide Ox's own entry).
-- Free for rally: printed (Chasm Guide) or not (Turntimber Ranger).
openingWord :: Text.Text -> [Text.Text]
openingWord opens =
  (Monad.guard (opens == Text.pack "Whenever an enchantment you control enters") *> [Text.pack "Constellation \8212 "])
    <> ( do
           Monad.guard (opens == Text.pack "Whenever another creature you control enters")
           [Text.pack "Alliance \8212 "]
       )
    <> (Monad.guard (Text.isPrefixOf (Text.pack "Whenever ") opens && Text.isSuffixOf (Text.pack " or another Ally you control enters") opens) *> [Text.pack "Rally \8212 "])
    <> (Monad.guard (opens == Text.pack "At the beginning of your second main phase") *> [Text.pack "Survival \8212 "])

-- | The ability word (CR 207.2c) Oracle text may print before a spell's, a
-- triggered or a static ability's effect that reads this. Free for fathomless
-- descent: printed (Chupacabra Echo, Song of Stupefaction, Terror Tide) or not
-- (Cloud of Darkness, under its flavor word). Free for undergrowth: printed
-- (Kraul Foragers, Lotleth Giant) or not, over a count of the creature cards in
-- your graveyard. Free for imprint: printed (Spellbinder).
effectWord :: Text.Text -> [Text.Text]
effectWord effect =
  (Monad.guard (Text.isInfixOf (Text.pack "the number of permanent cards in your graveyard") effect) *> [Text.pack "Fathomless descent \8212 "])
    <> (Monad.guard (Foldable.any (\x -> Text.isInfixOf x effect) [Text.pack "creature card in your graveyard", Text.pack "creature cards in your graveyard"]) *> [Text.pack "Undergrowth \8212 "])
    -- Free for imprint (CR 207.2c): printed (Spellbinder), over a card exiled from your hand.
    <> (Monad.guard (Text.isPrefixOf (Text.pack "You may exile ") effect && Text.isSuffixOf (Text.pack " card from your hand.") effect) *> [Text.pack "Imprint \8212 "])

-- | Whether the condition is the source's own status ("this creature is
-- attacking"), as 'counted' reads it, after which the source is "it".
aboutSource :: Condition.Condition -> Bool
aboutSource c = case c of
  Condition.Compares (Compares.MkCompares (Quantity.Count n) _ _)
    | Scope.InZone (InZone.MkInZone Zone.Battlefield _) <- Count.scope n -> Foldable.elem Filter.Type.IsSource (case Count.filter n of Filter.Type.And fs -> fs; f -> [f])
  _ -> False

-- | A player as the subject of a condition, with the verb "have" agreeing:
-- ("you", "have"), ("that player", "has").
holder :: Target.Context -> PlayerRef.PlayerRef -> [(Text.Text, Text.Text)]
holder context who = case who of
  PlayerRef.Relative PlayerRelation.You -> [(Text.pack "you", Text.pack "have")]
  PlayerRef.Relative PlayerRelation.Opponent -> [(Text.pack "an opponent", Text.pack "has")]
  PlayerRef.InSlot s | Just word <- Map.lookup s (Target.bound context) -> [(word, Text.pack "has")]
  _ -> []

-- | A count compared with a number, as words before a noun and the noun's
-- number: "no" creatures, "a" card, "seven or more" cards, "two or fewer"
-- cards.
quantifier :: Comparison.Comparison -> Integer -> [(Text.Text -> Text.Text, Filter.Number)]
quantifier comparison k = case comparison of
  _ | k == 0, Foldable.elem comparison [Comparison.Exactly, Comparison.AtMost] -> [(const (Text.pack "no"), Filter.Plural)]
  Comparison.AtLeast
    | k == 1 -> [(Prose.article, Filter.Singular)]
    | k > 1 -> [(const (Prose.cardinal k <> Text.pack " or more"), Filter.Plural)]
  Comparison.AtMost | k > 0 -> [(const (Prose.cardinal k <> Text.pack " or fewer"), Filter.Plural)]
  _ -> []

-- | The source's status, a count of it alone compared with one: "this creature
-- is tapped" (Acrobatic Cheerleader).
sourceStatus :: Target.Context -> Filter.Type.Filter Keyword.Keyword -> Comparison.Comparison -> Integer -> [Text.Text]
sourceStatus context f comparison k = do
  Monad.guard (comparison == Comparison.AtLeast && k == 1)
  p <- Filter.phrase f (Target.keyword context)
  Monad.guard (Foldable.null (Filter.nouns p) && Foldable.null (Filter.qualifiers p) && not (Foldable.null (Filter.adjectives p)))
  status <- Filter.describe Filter.Singular (Filter.MkNoun Text.empty Nothing) p
  [Target.self context <> (if f == Filter.Type.Not (Filter.Type.HasCardType CardType.Creature) then Text.pack " isn't a creature" else Text.pack " is " <> status)]

-- | A count of members of a zone compared with a number: cards in a hand or
-- in your graveyard, permanents a player controls or on the battlefield, or
-- the source alone, whose status the condition is.
counted :: Target.Context -> Count.Count Quantity.Quantity -> Comparison.Comparison -> Integer -> [Text.Text]
counted context n comparison k = case Count.scope n of
  Scope.OverBound BoundReading.AsBound slot | slot == Target.selfSlot -> sourceStatus context (Count.filter n) comparison k
  -- "there are seven or more cards in your graveyard" (CR 404.1).
  Scope.InZone (InZone.MkInZone Zone.Graveyard who@(PlayerRef.Relative PlayerRelation.You)) -> do
    p <- Filter.phrase (Count.filter n) (Target.keyword context)
    (before, number) <- quantifier comparison k
    plain <- Filter.describe number Target.card (Filter.merge p (Filter.MkPhrase [] [Target.card] []))
    (noun, _) <- Target.andOr (plain, number)
    place <- Target.zoneOf Zone.Graveyard who
    -- Free: "there is" or "there's" a card (First-Time Flyer).
    -- Free: "you have" them there (Oversold Cemetery).
    there <- (if number == Filter.Singular then [Text.pack "there is", Text.pack "there's"] else [Text.pack "there are"]) <> [Text.pack "you have"]
    -- Free: the card is "in your graveyard" without "there is" (Windwright Mage).
    [there <> Text.pack " " <> before noun <> Text.pack " " <> noun <> Text.pack " " <> place]
      <> (Monad.guard (number == Filter.Singular) *> [before noun <> Text.pack " " <> noun <> Text.pack " is " <> place])
  Scope.InZone (InZone.MkInZone Zone.Hand who)
    | Count.filter n == Filter.Type.And [] -> do
        (subject, have) <- holder context who
        (before, number) <- quantifier comparison k
        let cards = if number == Filter.Singular then Text.pack "card" else Text.pack "cards"
        [subject <> Text.pack " " <> have <> Text.pack " " <> before cards <> Text.pack " " <> cards <> Text.pack " in hand"]
  Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer)) -> do
    let conjuncts = case Count.filter n of
          Filter.Type.And fs -> fs
          f -> [f]
    case (filter (== Filter.Type.IsSource) conjuncts, filter (/= Filter.Type.IsSource) conjuncts) of
      ([_], rest) -> sourceStatus context (Filter.Type.And rest) comparison k
      ([], _) -> do
        let controls f = case f of
              Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You) -> True
              Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent) -> True
              Filter.Type.HeldByBound Holder.Controller _ -> True
              _ -> False
            (controllers, rest) = (filter controls conjuncts, filter (not . controls) conjuncts)
        -- Free: a count over several nouns joins them with "and/or" (Tend the
        -- Sprigs' "seven or more lands and/or Treefolk").
        p <- ListUtils.nubOrd (Filter.phrase (Filter.Type.And rest) (Target.keyword context) <> Filter.phraseJoining Filter.Inclusive (Filter.Type.And rest) (Target.keyword context))
        -- Also "at least five" of what a player controls (Roiling Canopy).
        (before, number) <-
          quantifier comparison k <> (Monad.guard ((comparison == Comparison.AtLeast) && (k > 1)) *> [(const (Text.pack "at least " <> Prose.cardinal k), Filter.Plural)])
        noun <- Filter.describe number Target.permanent p
        -- Free for one of several nouns: one article (Moonlit Scavengers'
        -- "an artifact or enchantment") or one each (Sunpetal Grove's "a Forest
        -- or a Plains").
        some <- case Monad.guard (number == Filter.Singular) >> Text.stripPrefix (Text.pack "other ") noun of
          Just others -> [Text.pack "another " <> others]
          Nothing ->
            let parts = Text.Extra.splitOn (' ' :| "or ") noun
             in [before noun <> Text.pack " " <> noun]
                  <> (Monad.guard ((number == Filter.Singular) && (comparison == Comparison.AtLeast) && (k == 1) && (Foldable.length parts > 1)) *> [Text.intercalate (Text.pack " or ") (fmap (\part -> Prose.article part <> Text.pack " " <> part) parts)])
                  -- Free: "other" may close the count instead, "no Thopters other
                  -- than this creature" (Thopter Assembly).
                  <> do
                    Monad.guard (number == Filter.Plural)
                    others <- Maybe.maybeToList (Text.stripPrefix (Text.pack "other ") noun)
                    [before others <> Text.pack " " <> others <> Text.pack " other than " <> Target.self context]
        let denied = do
              Monad.guard (k == 0 && Foldable.elem comparison [Comparison.Exactly, Comparison.AtMost])
              one <- Filter.describe Filter.Singular Target.permanent p
              [Text.pack "you don't control " <> Prose.article one <> Text.pack " " <> one]
        case controllers of
          -- Free for none: "you don't control a Glimmer creature" (Glimmer
          -- Seeker).
          [Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)] ->
            [Text.pack "you control " <> some]
              <> denied
              -- Free for none outside one colour: "all nonland permanents you
              -- control are white" (Zealots en-Dal).
              <> ( do
                     Monad.guard (k == 0 && comparison == Comparison.Exactly)
                     ([Filter.Type.Not colour@(Filter.Type.HasColor _)], others) <- [List.partition (\f -> case f of Filter.Type.Not (Filter.Type.HasColor _) -> True; _ -> False) rest]
                     pOthers <- Filter.phrase (Filter.Type.And others) (Target.keyword context)
                     pColour <- Filter.phrase colour (Target.keyword context)
                     all' <- Filter.describe Filter.Plural Target.permanent pOthers
                     status <- Filter.describe Filter.Singular (Filter.MkNoun Text.empty Nothing) pColour
                     [Text.pack "all " <> all' <> Text.pack " you control are " <> status]
                 )
          -- The count totals every opponent's permanents, so "an opponent
          -- controls" reads the same only for "a": "your opponents control
          -- eight or more lands" (Turbulent Crater).
          [Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)] ->
            (Monad.guard ((comparison == Comparison.AtLeast) && (k == 1)) *> [Text.pack "an opponent controls " <> some])
              <> [Text.pack "your opponents control " <> some]
              -- Free for none: "no opponent controls a white or blue creature"
              -- (Kavu Runner).
              <> ( do
                     Monad.guard (k == 0 && Foldable.elem comparison [Comparison.Exactly, Comparison.AtMost])
                     one <- Filter.describe Filter.Singular Target.permanent p
                     [Text.pack "no opponent controls " <> Prose.article one <> Text.pack " " <> one]
                 )
          [Filter.Type.HeldByBound Holder.Controller s] | Just word <- Map.lookup s (Target.bound context) -> [word <> Text.pack " controls " <> some]
          -- Free: "there are no Zombies on the battlefield" (Sarcomancy) or
          -- "no creatures are on the battlefield" (Pestilence, Sixth Edition),
          -- and for one or more "any player controls a black permanent"
          -- (Knight of Grace).
          [] ->
            let be = if number == Filter.Singular then Text.pack "is" else Text.pack "are"
                -- Free for one attacker: "a Rat is attacking" (Charging
                -- Hooligan).
                attacking = do
                  Monad.guard (comparison == Comparison.AtLeast && k == 1)
                  others <- [filter (/= Filter.Type.IsAttacking Nothing) rest]
                  Monad.guard (Foldable.length others < Foldable.length rest && not (Foldable.null others))
                  q <- Filter.phrase (Filter.Type.And others) (Target.keyword context)
                  one <- Filter.describe Filter.Singular Target.permanent q
                  [Prose.article one <> Text.pack " " <> one <> Text.pack " is attacking"]
             in [Text.pack "there " <> be <> Text.pack " " <> some <> Text.pack " on the battlefield", some <> Text.pack " " <> be <> Text.pack " on the battlefield"]
                  <> ( do
                         Monad.guard (comparison == Comparison.AtLeast)
                         Monad.guard (k == 1)
                         [Text.pack "any player controls " <> some]
                     )
                  <> attacking
          _ -> []
      _ -> []
  _ -> []
