{-# LANGUAGE Safe #-}

module Parun.Engine.Quantity where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.Map as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.ManaCount as ManaCount
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.NameWords as NameWords
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityAct as AbilityAct
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivationsThisTurn as ActivationsThisTurn
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.AgainstLastCardExiledWith as AgainstLastCardExiledWith
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AtMost as AtMost
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackWindow as AttackWindow
import qualified Parun.Types.BlockCompany as BlockCompany
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFrom as CastFrom
import qualified Parun.Types.CastOrigin as CastOrigin
import qualified Parun.Types.CastWindow as CastWindow
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CommanderColors as CommanderColors
import qualified Parun.Types.CompletedDungeon as CompletedDungeon
import qualified Parun.Types.ControlChanged as ControlChanged
import qualified Parun.Types.ControlClock as ControlClock
import qualified Parun.Types.ControlWindow as ControlWindow
import qualified Parun.Types.ControllerGrant as ControllerGrant
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.CrownHeld as CrownHeld
import qualified Parun.Types.CrownMoment as CrownMoment
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageExtent as DamageExtent
import qualified Parun.Types.DamageTally as DamageTally
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.Devotion as Devotion
import qualified Parun.Types.DevotionColors as DevotionColors
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.Discarded as Discarded
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.DraftNoteTally as DraftNoteTally
import qualified Parun.Types.EventShape as EventShape
import qualified Parun.Types.EventTeamTally as EventTeamTally
import qualified Parun.Types.ExileMark as ExileMark
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Exponentiation as Exponentiation
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LandPlayed as LandPlayed
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LetterCount as LetterCount
import qualified Parun.Types.LifeStart as LifeStart
import qualified Parun.Types.LifeTally as LifeTally
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.MovedBetween as MovedBetween
import qualified Parun.Types.NameStickerTest as NameStickerTest
import qualified Parun.Types.NoteFold as NoteFold
import qualified Parun.Types.NoteReading as NoteReading
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectDamage as ObjectDamage
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PastActivation as PastActivation
import qualified Parun.Types.PastRoll as PastRoll
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Types.PlayerCountersRemoved as PlayerCountersRemoved
import qualified Parun.Types.PlayerDesignationTally as PlayerDesignationTally
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.PowerToughnessSticker as PowerToughnessSticker
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Quotient as Quotient
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.Types.Rounding as Rounding
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotArity as SlotArity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.SpellWasCast as SpellWasCast
import qualified Parun.Types.StartingLifeTotal as StartingLifeTotal
import qualified Parun.Types.StaticRead as StaticRead
import qualified Parun.Types.StickerContent as StickerContent
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.StoredResult as StoredResult
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.Times as Times
import qualified Parun.Types.TimesHappened as TimesHappened
import qualified Parun.Types.TurnOpening as TurnOpening
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnTally as TurnTally
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.Types.VotesReceived as VotesReceived
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange

-- Nothing when the value cannot be determined.
--
-- `viewOf` and `context` are INJECTED rather than built here for module-cycle
-- reasons: Parun.Engine.Projection imports this module, so nothing here can ask
-- the projection for a candidate's characteristics or the current perspective.
-- They flow through to Parun.Engine.Count.evaluate for the Count arm; every
-- other arm ignores them.
--
-- CR 109.5 / 604.3a(3): whose "you" a quantity means is the CALLER's choice of
-- context. Projection.applyModification builds its context from the effect's
-- SOURCE's controller, Projection.applyCharacteristicPT from the OBJECT's own
-- controller, and Resolve from the resolving spell or ability's.
--
-- The ONE-OBJECT case, where CR 601.2b's announced X was stamped on the very
-- object every other arm reads -- true of a spell and of every caller outside a
-- resolution. evaluateFor below is where the two objects part company.
evaluate :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ObjectId.ObjectId -> Quantity.Quantity -> Maybe Integer
evaluate viewOf context gs oid = evaluateFor viewOf context gs oid oid

-- The same fold with CR 601.2b's X taken from `announcedOn` instead of from
-- `oid`, because for an ACTIVATED ability they are different objects:
--
--   * `announcedOn` is the object ON THE STACK. That is where the announced
--     value is stamped -- Cast.castSpell stamps the spell's new incarnation,
--     Activate.activateAbility stamps the ability object -- so it is the only
--     place the value can be read back from.
--   * `oid` is the ability's SOURCE (CR 113.7), which every other arm reads and
--     which an activation cost may well have destroyed -- Cinder Elemental pays
--     with the very permanent the ability names, so by resolution CR 400.7 has
--     left its id naming nothing, and CR 113.7a is what lets the ability
--     resolve regardless (#544).
--
-- Quantity.InSlot asks `announcedOn` FIRST, then the context's boundAmounts,
-- then `oid`, and then Scratch.ambientAmounts. See the arm itself.
evaluateFor :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ObjectId.ObjectId -> ObjectId.ObjectId -> Quantity.Quantity -> Maybe Integer
evaluateFor viewOf context gs announcedOn oid = evaluateAgainst viewOf context gs announcedOn (Just oid) (viewOf oid)

-- The same fold aimed at a candidate that MAY NOT BE AN OBJECT. `mOid` is the
-- object the evaluation is aimed at and `mView` its characteristics; every
-- caller but one supplies both, through evaluateFor above.
--
-- The exception is a member of an Aggregation.Greatest over Scope.InHistory,
-- which has a view and no object: CR 608.2i's snapshot describes a past event
-- rather than anything on the battlefield now. So the view is passed
-- alongside rather than looked up from `mOid`, and the arms that read
-- characteristics read it; Quantity.InSlot, which reads BINDINGS rather than
-- characteristics, has only `announcedOn` to fall back on there, and that is
-- the object the fold's own resolution owns.
--
-- Exhaustive, not over Parun.Engine.Children: an interpreter, every arm a reading of its own.
evaluateAgainst :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> Maybe Filter.View -> Quantity.Quantity -> Maybe Integer
evaluateAgainst viewOf context gs announcedOn mOid mView quantity =
  let recur = evaluateAgainst viewOf context gs announcedOn mOid mView
      -- CR 607.5: the acquisition whose payments the reader is linked to, asking
      -- about its own source; of any other object it asks whether a cost was
      -- paid at all (CR 702.33d).
      payer = case mOid of
        Just oid | Filter.source context == Just oid -> Count.readerAcquisition context oid gs
        _ -> Acquisition.Own
      -- CR 707.2: a granted instance is no part of the copy. A regression
      -- fence: no granted keyword's payment is asked about after a later copy.
      castLinked keyword =
        payer == Acquisition.Own
          || not (Keyword.linksCastPayment keyword)
          || case mOid >>= (\oid -> Game.lookupObject oid gs) >>= Object.castInstance of
            Just (KeywordInstance.Granted {}) -> True
            _ -> False
      -- Was this player dealt damage during that turn? Game.damagedPlayer is
      -- the reader under both this fold and the Filter.DealtDamageThisTurn atom
      -- a player candidate answers, so they cannot come apart; see it for CR
      -- 120.3a's recipient and for CR 120.8's zero.
      wasDealtDamage which kind by = Game.wasDealtDamage which (Filter.windowPlayer which context) kind by gs
      -- CR 102.1's reference, resolved by Count.playersFor for every arm but the
      -- fold's own candidate. That one is answered HERE because this is where the
      -- candidate is: Count.evaluate's Scope.OverPlayers arm hands each candidate
      -- to this reader as a Parun.Engine.Count.playerView, whose identity IS the
      -- player, and no id names it for that function's ViewOf to be asked with.
      --
      -- Nothing wherever the evaluation is not aimed at a player -- an object
      -- candidate's view carries no identity, and an evaluation outside a fold
      -- carries no candidate at all -- which is Parun.Types.PlayerRef.Candidate's
      -- own stated answer there.
      playersOf ref = case ref of
        PlayerRef.Candidate -> fmap pure (mView >>= Filter.playerIdentity)
        -- Every other arm is Parun.Engine.Players.named's, through the view
        -- passed here -- CR 608.2h reaches a controller arm that way: Spikeshell
        -- Harrier reads the speed of the player who controlled the permanent its
        -- own earlier clause has already bounced.
        _ -> Count.playersFor viewOf context gs ref
      -- playersOf for a tally of what happened, whose players are judged over
      -- every seat that began the game (CR 800.4i) within the reader's range (CR
      -- 801.11).
      historyPlayersOf ref = case ref of
        PlayerRef.Candidate -> playersOf ref
        _ -> Count.historyPlayersFor viewOf context gs ref
      -- CR 901.12c: the one player a "your" quantity reads, or under
      -- Count.zoneHolder the planar team, each member's share summed
      -- (docs/decisions/a-planes-you-is-the-planar-team.md). Nothing for
      -- a reference naming several players otherwise.
      yoursOf readPlayers ref =
        let held = Count.zoneHolder context ref
         in case readPlayers held of
              Just [pid] -> Just [pid]
              Just pids | held /= ref, not (Foldable.null pids) -> Just pids
              _ -> Nothing

      -- Every entry onto the battlefield this log records for one id. A list and not
      -- a Maybe: CR 400.7 makes each arrival a new object, so at most one entry can
      -- name a given id, and folding over the log is what says so rather than
      -- assuming it.
      entriesOf oid = do
        ev <- Foldable.toList (Turn.eventsThisTurn gs)
        zc <- Maybe.maybeToList (Game.enteredBattlefieldChange (LoggedEvent.event ev))
        Monad.guard (ZoneChange.object zc == oid)
        pure zc
   in case quantity of
        Quantity.Literal n -> Just n
        -- CR 202.3 / 208.1 read through the injected view, so this arm never
        -- learns whether it is looking at a live projection or a CR 608.2h snapshot
        -- -- the caller decides that by which ViewOf it supplies
        -- (Projection.fullView vs. Projection.viewWithLastKnown). Mana value too,
        -- since CR 707.2 makes mana cost copiable: a Clone entering as a copy of
        -- Darksteel Myr has mana value 3 and not the 4 its own printed {3}{U} would
        -- give. Which face the printed cost came off (CR 712.6d, CR 708.2a) is
        -- settled at the projection's seed.
        --
        -- Nothing when the view cannot say: no object to ask, no power or toughness
        -- (not a creature, CR 208.3), or gone with no last known information kept.
        -- An ability on the stack answers CR 202.3a's 0 like any other object
        -- (Projection.View.baseCharacteristics), and the CR 613 projection
        -- (Projection.fullView, Projection.viewUpTo) projects an object in any
        -- zone, so answers CR 202.3 off the battlefield too.
        --
        -- Under Filter.zeroMissingPowerToughness an OBJECT lacking power or
        -- toughness reads CR 107.2's 0 instead (One with the Stars' ruling of
        -- 2020-01-24); no object, or a player, still reads Nothing. Proved in a
        -- condition by data/scenarios/condition's Yorvo pair, and in an amount by
        -- its Drizzt Do'Urden pair.
        -- CR 107.3c: a keyword whose X its text defines adds that X as counted
        -- now, against the same object, to the printed total Filter.measureOf
        -- reads (Takeno, Samurai General over Fumiko the Lowblood's bushido X;
        -- docs/decisions/points-of-a-defined-bushido-x-are-counted-now.md).
        -- A tally's "you" is this context's, which Takeno's "you control" makes
        -- the bearer's controller too. An X that cannot be counted adds 0.
        -- data/scenarios/takeno-gives-fumiko-a-point-per-attacking-creature.json
        -- proves it.
        Quantity.Measure measure@(Measure.TotalKeywordValue family) ->
          mView >>= \view ->
            let defined = do
                  (keyword, count) <- Map.toList (Filter.keywords view)
                  Monad.guard (Keyword.familyOf keyword == Just family)
                  n <- Maybe.maybeToList (Keyword.definedCountOf keyword)
                  pure (toInteger count * Maybe.fromMaybe 0 (recur (Keyword.keywordCount n)))
             in fmap (+ Foldable.sum defined) (Filter.measureOf measure view)
        Quantity.Measure measure ->
          mView >>= \view ->
            Foldable.asum
              [ Filter.measureOf measure view,
                if Filter.zeroMissingPowerToughness context && Maybe.isNothing (Filter.playerIdentity view) && Foldable.elem measure [Measure.Power, Measure.Toughness, Measure.TotalPowerAndToughness] then Just 0 else Nothing
              ]
        -- Alchemy's intensity, read off the same view in every zone: Static
        -- Discharge reads its own on the stack.
        Quantity.Intensity -> mView >>= Filter.intensity
        -- Off the same view, so a copy reads its copiable cost (CR 707.2) and a
        -- countered spell its last known one (CR 608.2h); CR 709.4b's combined
        -- cost included, and no mana cost holds none.
        Quantity.ManaSymbolCount kind -> fmap (toInteger . Foldable.length . filter (ManaSymbolText.isOfKind kind) . foldMap ManaCost.unwrap . Filter.manaCost) mView
        -- A value bound into the slot, read off the object on the stack, then out of
        -- the announcement the context carries, then off the object the evaluation is
        -- aimed at, and last out of the ambient channel. Nothing when none of the four
        -- holds an amount: the producing effect has not run, or bound nothing.
        --
        -- The object on the stack comes first because the number is that ability's own
        -- (CR 603.12, 608.2c): a permanent can hold one only from an event it resolved
        -- itself (the third reading below), and an ability waiting on the stack keeps
        -- the one it captured. The scenario
        -- cr-603-12-magma-pummeler-s-waiting-trigger-deals-the-counters-removed-for-it
        -- proves it.
        --
        --   * `announcedOn` holds what the resolution bound (Resolve's
        --     bindAmountSlot, Bane of Progress' "for each permanent destroyed this
        --     way"), CR 601.2b's announced X, and what CR 603.3 put there as the
        --     trigger was gathered (Event.eventBindings): Selfless Squire's "that
        --     many" (CR 615.13), Sanguine Bond's and Exquisite Blood's "that much"
        --     (CR 119.9, 119.3), Shroofus Sproutsire's "that many" (CR 510.2).
        --   * Filter.Context's boundAmounts holds it where `announcedOn` is not the
        --     stack object. Target.slotContext evaluates a slot's CR 202.3 computed
        --     bound against the source, before CR 603.3d's ability or CR 601.2c's
        --     spell carries any binding: Venerable Warsinger's "mana value X or less
        --     ... where X is the amount of damage this creature dealt to that
        --     player", Stir the Grave's X. A clause's condition is evaluated against
        --     the source too, under Slots.effectContext's copy of the resolving
        --     object's amounts. Its place ahead of the third is a regression fence: no
        --     test tells the two orders apart.
        --   * `mOid` holds it for an object other than the resolving one: the object
        --     Quantity.AgainstSlot aims at (Way of the Mind Sculptor's counters
        --     removed to activate that ability), and a spell a trigger of its own
        --     reads X off. A permanent holds one only as the resolving object of
        --     instructions with no stack object (Resolve's runCarrying).
        --   * Scratch.ambientAmounts holds it for the span of one CR 615.5 rider
        --     (Resolve.runPreventionRider, Inkshield's "for each 1 damage prevented
        --     this way"), where the shielded recipient can be a player; of one queued
        --     DamageRewrite.RunEffects entry (Resolve.runDamageRewriteEffect,
        --     Soul-Scar Mage's "that many"); and of one mana ability's clauses
        --     (Cost.tapForManaWith, Springjack Pasture's X, CR 605.3b). None has an
        --     ability object to bind it on. Empty while no such writer runs.
        --
        -- A card's own bind and an event's stamp never share a name: no card may name
        -- a reserved slot, as a target slot (Parun.CardSpec's reservedDeclarations) or
        -- as an effect's bound SlotName (its reservedBindings).
        --
        -- A holder that no longer exists is read off GameState.detachedBindings,
        -- CR 730.5's resumed resolution: a wish inside the subgame took the
        -- spell's own card, and what the resolution bound since is filed there.
        -- Parun.OutsideTheGameSpec's Synthetic Subgame Tithe case proves it.
        Quantity.InSlot slot ->
          let boundOn holder = Binding.signedAmountOf slot (maybe (Map.findWithDefault Map.empty holder (GameState.detachedBindings gs)) Object.bindings (Game.lookupObject holder gs))
           in Foldable.asum [boundOn announcedOn, Map.lookup slot (Filter.boundAmounts context), mOid >>= boundOn, Map.lookup slot (Scratch.ambientAmounts (GameState.scratch gs))]
        -- CR 601.2d: the recipient's part of the slot's announced division, which
        -- the caller applying the effect to that recipient hands over.
        Quantity.Share slot -> fmap toInteger (Map.lookup slot (Filter.shares context))
        -- CR 701.4b: was the action taken at all? The BINDING alone answers it,
        -- read out of the announcement's context rather than off the board, which
        -- is what the rule's "regardless of whether or not the revealed card or
        -- chosen permanent still has that quality" asks for -- the object may
        -- have changed zones, lost the quality, or ceased to exist since the
        -- payment, and none of that is this phrase's question. The cost's own
        -- Filter settled the quality when the slot was bound.
        --
        -- Never Nothing: an unbound slot is an honest 0 (the payer did not take
        -- the action) rather than a hole, which is InSlot's answer above turned
        -- around -- that arm asks for a number a slot HOLDS, this one for whether
        -- the slot is there.
        --
        -- A slot holding an AMOUNT is there too: rule 701.67a's waterbend
        -- payment may tap nothing, so Binding.waterbendCost records the amount
        -- paid rather than an object (Spirit Water Revival).
        Quantity.WasBound slot ->
          Just (if Set.null (Map.findWithDefault Set.empty slot (Filter.slotObjects context)) && Map.notMember slot (Filter.boundAmounts context) then 0 else 1)
        -- WasBound's count rather than its yes-or-no, off the binding for the
        -- same reason: an attacker that has since left the battlefield still
        -- counts toward Screaming Swarm's "that many" (CR 608.2i). Players
        -- count beside objects: Fireball's "among any number of targets" counts
        -- a targeted player, and data/scenarios/divided-evenly proves it.
        Quantity.BoundCount slot ->
          Just (toInteger (Set.size (Map.findWithDefault Set.empty slot (Filter.slotObjects context)) + Set.size (Map.findWithDefault Set.empty slot (Filter.slotPlayers context))))
        -- CR 123.6e's "that sticker", off the binding, WasBound's posture: an
        -- unplaced sticker is an honest 0.
        Quantity.UniqueVowelsOnSticker slot -> case Map.lookup slot (Filter.slotStickers context) of
          Nothing -> Just 0
          Just ref -> case Game.stickerContent ref gs of
            Just (StickerContent.Name ws) -> Just (toInteger (NameWords.uniqueVowels ws))
            _ -> Just 0
        -- CR 701.38a's tally, off the binding as UniqueVowelsOnSticker reads its
        -- sticker: a player or slot the tally does not hold is an honest 0.
        -- Nothing for a reference naming anything but exactly one player,
        -- LifeTotal's arity.
        Quantity.VotesReceived received -> case playersOf (VotesReceived.player received) of
          Just [pid] -> Just (toInteger (Map.findWithDefault 0 pid (Map.findWithDefault Map.empty (VotesReceived.slot received) (Filter.slotVotes context))))
          _ -> Nothing
        -- CR 208.2: a bare star has no value of its own. Both readers of a
        -- characteristic-defining P/T substitute the object's quantity for it first,
        -- through Projection.seedCharacteristicPT at the projection's seed
        -- (Projection.baseCharacteristics), in every zone as CR 604.3 asks -- so
        -- reaching this arm means the star was never resolved, honestly Nothing rather
        -- than a hole.
        Quantity.Star -> Nothing
        -- CR 608.2b: an effect may require information about a TARGET, which is not
        -- the ability's source (CR 113.7). Re-aim the fold at the object the slot
        -- names, so a payload can read the thing it points at. The CONTEXT rides
        -- through unchanged -- CR 109.5's "you" is still the resolving controller's --
        -- and only the object moves, which is what makes every object-reading arm
        -- (Power, ManaValue, ObjectCounters, HasDesignation) work under it at once.
        --
        -- `announcedOn` is fixed too, for the Count arm's reason: CR 601.2b's X belongs
        -- to the resolving object however the evaluation is aimed.
        --
        -- Nothing when the slot names no object. Filter.slotObjects is empty outside a
        -- resolution and omits an illegal slot (CR 608.2b) and a player recipient, and
        -- Filter.soleInSlot declines a slot naming SEVERAL rather than picking one
        -- of them -- so the four cases collapse onto the one answer, unanswered, which
        -- every caller already treats as a no-op.
        --
        -- A slot holding the mana a payment spent (Binding.paidMana) names no
        -- object: the payload is read against the resolving object with that
        -- mana as what was spent, so ManaSpent counts the payment -- Balduvian
        -- Fallen's "for each {B} or {R} spent this way".
        --
        -- Unprinted: any other payload aimed there, which would read the
        -- resolving object itself; Parun.EffectLintSpec's "no card aims anything
        -- but a mana-spent read at a payment's mana" keeps it out of card data.
        --
        -- Terminating: the payload is a strictly smaller subterm.
        Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot inner) -> case Filter.soleInSlot Filter.slotObjects slot context of
          Nothing -> do
            spent <- Binding.manaOf slot (maybe Map.empty Object.bindings (Game.lookupObject announcedOn gs))
            evaluateAgainst viewOf context gs announcedOn (Just announcedOn) (fmap (Filter.spending spent) (viewOf announcedOn)) inner
          Just oid -> evaluateAgainst viewOf context gs announcedOn (Just oid) (viewOf oid) inner
        -- CR 607.2a's other half of the AgainstSlot posture: a STATIC ability has no
        -- resolution and so no slot to aim at, and the objects it wants are the ones
        -- in the payload's pile of its own source (Game.linkedPile). Re-aim the fold at each
        -- of them in turn and SUM, which is CR 607.3: "if these answers are used to
        -- determine the value of a variable, the sum of the answers is used". One
        -- exiled card, the ordinary case, sums to itself.
        --
        -- The membership test is the relation and not a zone sweep, so a card
        -- exiled by a second copy of the same printing is not counted. Parun.PowerToughnessSpec's "CR
        -- 607.2a/613.4c the static ability reads the card its own trigger exiled" is
        -- what proves that half: it leaves an unlinked card sitting in exile, which a
        -- zone sweep would add in.
        --
        -- Game.linkedPile's GameState.exile intersection is a REGRESSION FENCE rather than
        -- proven behaviour. Dropping it leaves the suite green, because CR 400.7 mints
        -- a new object as the card leaves exile and the stale key then projects
        -- nothing -- so both readings answer the same. It is kept because CR 400.7 is
        -- what the sentence means: the pile is the cards that are in exile now.
        --
        -- An empty pile is 0 and not Nothing, which is the sum of no answers; a member
        -- that cannot answer (an exiled card with no power) makes the whole read
        -- Nothing, which is Plus' posture.
        --
        -- `Filter.source` and not `mOid`, since rule 607.2a links two abilities of one
        -- OBJECT and the object this quantity is aimed at need not be the ability's
        -- source. Nothing when the context names no source at all.
        --
        -- Under OwnAbilities every exiling ability of the source counts, whatever
        -- its name: the reference names none, so CR 607.4 links it to each of
        -- them. Each, that is, but one the source acquired from an exiled card (CR
        -- 607.5, Binding.isLinkedExile): data/scenarios/living-lore-counts-only-the-card-it-exiled-as-it-entered.json
        -- is the proof. CraftMaterials is the craft link alone (CR 702.167c), a
        -- REGRESSION FENCE: no board in the suite gives a crafted permanent that
        -- reads it an exiling ability too.
        --
        -- A reader that is itself an acquired ability reads only its own pair's
        -- exiles (Filter.reader): data/scenarios/myr-welder-acquired-soul-foundry-reads-no-card.json
        -- is the proof.
        --
        -- Read under the reader's acquisition (Filter.sourceAcquisition), so a
        -- reference a copy effect brought sees only what its own copied pair
        -- exiled (CR 607.5): data/scenarios/copy/cr-607-5-dermotaxi-as-a-copy-of-living-lore-reads-no-card-and-dies.json
        -- is the proof.
        --
        -- Terminating: the payload is a strictly smaller subterm.
        Quantity.AgainstExiledPile (AgainstExiledPile.MkAgainstExiledPile pile criterion inner) ->
          case Filter.source context of
            Nothing -> Nothing
            Just src -> fmap Foldable.sum (traverse (\o -> evaluateAgainst viewOf context gs announcedOn (Just o) (viewOf o) inner) (filter (matchesCard viewOf context criterion) (Game.linkedPile (Filter.perspective context) (Filter.reader context) (Count.readerAcquisition context src gs) pile src gs)))
        -- The arm above narrowed to ONE card, lastCardExiledWith's, so there is
        -- nothing to sum. Nothing when no linked card matches: "the last creature
        -- card exiled with it" is then no card at all.
        --
        -- Terminating: the payload is a strictly smaller subterm.
        Quantity.AgainstLastCardExiledWith (AgainstLastCardExiledWith.MkAgainstLastCardExiledWith criterion inner) ->
          lastCardExiledWith viewOf context gs criterion >>= \o -> evaluateAgainst viewOf context gs announcedOn (Just o) (viewOf o) inner
        -- Nothing propagates from any operand rather than reading CR 107.2's 0,
        -- because an operand's Nothing is also CR 608.2b's unfilled slot, which is
        -- no number at all. A missing power or toughness gets its 0 at the leaf
        -- (the Measure arm, under Filter.zeroMissingPowerToughness), and a CDA's
        -- calculation from determineWith.
        --
        -- Except under a Times whose factor is 0: the factor is the gate ("if
        -- this spell's madness cost was paid, ... X ... instead"), and a gated-off
        -- term is never read, so Avacyn's Judgment cast from hand (CR 702.35b's
        -- cost unpaid) divides 2 with no X announced, as the scenario
        -- avacyns-judgment-cast-from-hand-divides-two-among-its-targets proves.
        Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes factor _))
          | recur factor == Just 0 -> Just 0
        Quantity.Arithmetic arithmetic -> fmap calculate (traverse recur arithmetic)
        -- Nothing propagates from the value as from any operand (the Arithmetic arm
        -- says why), but NOT from a limit: "not more than the creature's toughness"
        -- names no number when the target is no creature, which is not CR 107.2's
        -- undeterminable number (Parun.Types.AtMost), or Drain Life at a planeswalker
        -- would gain 0. A limit naming no number is skipped, so Drain Life at a
        -- battle gains all the damage dealt. So a limit is read without
        -- Filter.zeroMissingPowerToughness, which a resolution's context sets.
        Quantity.AtMost (AtMost.MkAtMost inner limits) ->
          let limit = evaluateAgainst viewOf context {Filter.zeroMissingPowerToughness = False} gs announcedOn mOid mView
           in fmap (\n -> Foldable.minimum (n : Maybe.mapMaybe limit (Foldable.toList limits))) (recur inner)
        -- CR 208.2a / 608.2h: delegate to the general Count fold (Parun.Engine.Count),
        -- which reads the CR 613 projection through the injected ViewOf. The second
        -- injection is this function itself, aimed at whichever CANDIDATE the fold is
        -- looking at, which is how Aggregation.Greatest reads a per-member quantity
        -- without Count importing this module. `announcedOn` stays FIXED across the
        -- candidates: CR 601.2b's X belongs to the resolving object. Terminating
        -- despite the mutual recursion -- a Greatest's payload is a strictly smaller
        -- subterm.
        --
        -- The fold's filter is aimed at `mOid` too, for Filter.IsAttachedTo Evaluated
        -- and Filter.IsEvaluated: under CR 613.4c that is the affected object,
        -- Bruenor Battlehammer's "it". `mView`, the view this evaluation was
        -- handed, goes with it for Shares at Evaluated (Coat of Arms, Locket of
        -- Yesterdays).
        --
        -- Aimed at a PLAYER, this count is a per-member quantity of a fold over
        -- players, and its Filter.HeldByRecipient reads that member, as
        -- PlayerRef.Candidate does there: Jace's Archivist's "the greatest number
        -- of cards a player discarded this way" (data/scenarios'
        -- jaces-archivist-draws-the-most-any-player-discarded-this-way).
        Quantity.Count c -> Count.evaluate viewOf (\mOid2 view -> evaluateAgainst viewOf context gs announcedOn mOid2 (Just view)) talliesWhatHappened candidateCounters context {Filter.evaluated = mOid, Filter.evaluatedView = mView, Filter.recipient = Foldable.asum [mView >>= Filter.playerIdentity, Filter.recipient context]} gs c
        -- CR 106.4: the mana-pool fold (Parun.Engine.ManaCount). Takes the ViewOf but
        -- not the second injection the Count arm above does: a mana unit has no
        -- characteristics for a projection to describe, so the view is there only to
        -- resolve WHOSE pool (CR 613.1b's layer-2 controller), and a ManaCount holds no
        -- inner Quantity for the reader to evaluate. It still needs the CONTEXT, which
        -- is what resolves its CR 109.5 "you" -- Omnath, Locus of Mana counts its own
        -- controller's pool.
        Quantity.ManaCount c -> ManaCount.evaluate viewOf context gs c
        -- CR 119.1: a player's life total, read STRAIGHT OFF GameState.players at the
        -- moment of the call for the reason the mana-pool arm above is -- CR 119.3
        -- adjusts a life total whenever an effect says so, with no state-based action
        -- and no priority pass owed in between, so a stored or sampled copy would go
        -- stale mid-resolution.
        --
        -- The PlayerRef is resolved by playersOf below -- Count.playersFor for every
        -- reference but the fold's own candidate -- which is what keeps one reference
        -- from meaning different players in different arms. Nothing for anything but
        -- EXACTLY ONE player: a life total is one player's scalar, so a reference
        -- naming several answers "whose?" rather than answering with a sum.
        --
        -- Maximising over several is a different shape and has its own spelling:
        -- Aggregation.Greatest over Scope.OverPlayers, with THIS arm reading each
        -- candidate through PlayerRef.Candidate -- Malignus is one such card, Daybreak
        -- Ranger // Nightfall Predator another -- and that shape is why nothing here
        -- folds.
        Quantity.LifeTotal ref -> case playersOf ref of
          Just [pid] -> fmap Player.life (Map.lookup pid (GameState.players gs))
          _ -> Nothing
        -- CR 103.4 / 119.1: LifeTotal's arm over the figure setup recorded, or the
        -- one Engine.fileTurnBegan did (CR 500.12).
        Quantity.StartingLifeTotal (StartingLifeTotal.MkStartingLifeTotal ref start) -> case playersOf ref of
          Just [pid] -> case start of
            LifeStart.AsGameBegan -> fmap Player.startingLife (Map.lookup pid (GameState.players gs))
            LifeStart.AsTurnBegan -> TurnRegisters.asTurnBegan (GameState.turn gs) >>= Map.lookup pid . TurnOpening.lives
          _ -> Nothing
        -- CR 103.2a: StartingLifeTotal's arm over the deck setup recorded.
        Quantity.StartingDeckSize ref -> case playersOf ref of
          Just [pid] -> fmap (toInteger . Foldable.sum . Player.startingDeck) (Map.lookup pid (GameState.players gs))
          _ -> Nothing
        -- CR 702.179e / 702.179f: a player's speed. LifeTotal's arm in every respect
        -- above -- read live, resolved through the same playersOf, and Nothing
        -- for a reference naming anything but exactly one player.
        --
        -- CR 702.179f is applied HERE and only here: "if that player has no speed,
        -- their speed is 0 for the purpose of an effect that refers to speed", and
        -- this arm IS such an effect's reading, so Player.speed of Nothing (CR
        -- 702.179b) answers Just 0. The outer Nothing means "which player?" went
        -- unanswered, which is a different claim -- a player the map does not hold at
        -- all is not a player with no speed.
        Quantity.Speed ref -> case playersOf ref of
          Just [pid] -> fmap (maybe 0 toInteger . Player.speed) (Map.lookup pid (GameState.players gs))
          _ -> Nothing
        -- CR 726.1 / 727.1: does that player hold the designation? LifeTotal's and
        -- Speed's arm in what it reads and how the reference is resolved, but NOT
        -- in arity: CR 726.3 / 727.3 make the holder unique, so a disjunction over
        -- the named players and a sum over them
        -- agree on every board, and Queen Marchesa's "if an opponent is the monarch" is
        -- answerable at any number of seats. The siblings keep their one-player
        -- restriction, where the multi-player answer really is an aggregation choice
        -- (#681). Relative AnyPlayer therefore asks "is there a monarch?", and the empty list a
        -- departure (CR 800.4) can leave behind answers 0. Nothing stays reserved for a
        -- reference that could not be resolved at all.
        --
        -- CR 726.5, for a condition or a count (Projection.View.layerTwo applies
        -- it to a control grant): NO MONARCH answers Just 0, not
        -- Nothing. No holder means CR 726.1's "there is no monarch
        -- in a game until an effect instructs a player to become the monarch", and a
        -- 0 on the measured side of a static ability's "as long as" clause makes that
        -- ability's continuous effect do nothing -- which is exactly what CR 726.5
        -- prescribes. Nothing would instead collapse to False through
        -- Condition.holds' undeterminable path, which reaches the same answer for
        -- this comparison by accident and would be the wrong claim about the rule.
        --
        -- CR 500.1: AsTurnBegan asks the same of the holder Engine.fileTurnBegan
        -- recorded, whoever has held it since (Knights of the Black Rose's ruling).
        Quantity.IsMonarch (CrownHeld.MkCrownHeld designation ref moment) -> case playersOf ref of
          Nothing -> Nothing
          Just pids ->
            let holder = case moment of
                  CrownMoment.Now -> Turn.holderOf designation gs
                  CrownMoment.AsTurnBegan -> Turn.holderAsTurnBegan designation gs
             in Just (if Foldable.any (\pid -> holder == Just pid) pids then 1 else 0)
        -- Tenacious Pup's ruling: a one-time boon is a delayed trigger that goes
        -- away as it fires (DelayedTrigger.expiry Nothing), so every marked
        -- entry still stored is unfired. Summed over the named seats.
        Quantity.Boons ref -> case playersOf ref of
          Nothing -> Nothing
          Just pids ->
            let held entry = DelayedTrigger.kind entry == DelayedKind.OneTimeBoon && Foldable.elem (DelayedTrigger.controller entry) pids
             in Just (toInteger (Foldable.length (Seq.filter held (StoredEffects.delayedTriggers (GameState.stored gs)))))
        -- CR 732.1: the game's designation, IsMonarch's posture -- the neither-state
        -- (Nothing) answers 0.
        Quantity.HasDaytime daytime -> Just (if GameState.daytime gs == Just daytime then 1 else 0)
        -- CR 702.131c / 702.195b: does that player have that rest-of-game mark?
        -- IsMonarch's arm in shape and in arity, reaching that arity from the
        -- opposite premise: rule 726.3 makes the monarch unique, so a disjunction
        -- over the named seats and a sum over them agree there, while CR 702.131c
        -- and CR 702.195b let every player hold the mark at once and the two come
        -- apart. The disjunction is still what a card asks -- "you have the city's
        -- blessing", "an opponent has an enduring story" -- where a sum would count
        -- a table rather than answer a question.
        --
        -- A player who has never had the mark answers Just 0 and not Nothing,
        -- IsMonarch's posture: "you don't have the city's blessing" is a state the
        -- rule names, so a 0 on the measured side of a static ability's "as long
        -- as" clause is the right reading. Nothing stays reserved for a reference
        -- that could not be resolved at all.
        Quantity.HasPlayerDesignation (PlayerDesignationTally.MkPlayerDesignationTally ref mark) -> case playersOf ref of
          Nothing -> Nothing
          Just pids -> Just (if Foldable.any (\pid -> maybe False (Set.member mark . Player.designations) (Map.lookup pid (GameState.players gs))) pids then 1 else 0)
        -- HasPlayerDesignation's disjunction over the named seats, over
        -- Player.eventTeam.
        Quantity.OnEventTeam (EventTeamTally.MkEventTeamTally ref team) -> case playersOf ref of
          Nothing -> Nothing
          Just pids -> Just (if Foldable.any (\pid -> maybe False ((== Just team) . Player.eventTeam) (Map.lookup pid (GameState.players gs))) pids then 1 else 0)
        -- CR 103.1: is that player the starting player? IsMonarch's
        -- disjunction over the named seats.
        --
        -- The head of GameState.seating, which CR 103.1's last sentence defines as
        -- the starting player's seat, and which that field is documented to be rotated
        -- to. It is never shortened by a departure, so a game whose starting player has
        -- left still answers with them -- the seat is the rule's subject, not who is
        -- still playing.
        --
        -- Under the shared team turns option every player on that seat's team is one
        -- (CR 103.1a, docs/decisions/whether-a-starting-teammate-is-the-starting-player.md).
        --
        -- An EMPTY roster answers 0 rather than Nothing, IsMonarch's posture: there is
        -- no starting player, which is a number, and Nothing stays reserved for a
        -- reference that could not be resolved at all.
        Quantity.IsStartingPlayer ref -> case playersOf ref of
          Nothing -> Nothing
          Just pids -> Just (if Foldable.any (\pid -> Foldable.any (Turn.sharesTurn gs pid) (Maybe.listToMaybe (GameState.seating gs))) pids then 1 else 0)
        -- CR 102.1: is that player the active player? The two arms above's shape again,
        -- and the simplest of the three: TurnRegisters.activePlayer is a PlayerId rather
        -- than a Maybe, so there is no "no active player" board for this arm to have a
        -- posture about.
        Quantity.IsActivePlayer ref -> case playersOf ref of
          Nothing -> Nothing
          Just pids -> Just (if Foldable.any (Turn.hasTurnRunning gs) pids then 1 else 0)
        -- CR 500.7: the count CastingRestriction.NotDuringFirstTurns reads, of
        -- exactly one player, LifeTotal's arity.
        Quantity.TurnsBegun kind ref -> case playersOf ref of
          Just [pid] -> Just (toInteger (Turn.turnsBegun kind pid gs))
          _ -> Nothing
        Quantity.TurnIs trait -> Just (if Turn.hasTrait trait gs then 1 else 0)
        -- CR 122.1: how many counters of a kind that player has. The third arm on
        -- LifeTotal's and Speed's terms -- live, one player only, through the same
        -- playersOf.
        --
        -- A kind the player's map does not hold answers 0 rather than Nothing, which
        -- is Player.counters' own convention and not this arm's invention: an absent
        -- key means the player has none of that counter, and "none" is a number. The
        -- outer Nothing is reserved for the reference, exactly as above.
        --
        -- "AN opponent has three or more poison counters" is therefore NOT written
        -- here: it is an existential over the opponents, and it gets LifeTotal's
        -- spelling -- Aggregation.Greatest over Scope.OverPlayers, with this arm
        -- reading each candidate through PlayerRef.Candidate, since a maximum of at
        -- least three and a member of at least three are the same claim. Viral
        -- Spawning's Corrupted clause is that card, and CastSpec's three-seat
        -- GrantedFlashback case is what proves the reading (a two-seat board cannot:
        -- there "an opponent" and "your opponent" name one player).
        Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally ref kind) -> case playersOf ref of
          Just [pid] -> fmap (\player -> toInteger (Foldable.sum (fmap (\one -> Map.findWithDefault 0 one (Player.counters player)) (countedKinds kind)))) (Map.lookup pid (GameState.players gs))
          _ -> Nothing
        -- CR 700.5: that player's devotion. Nothing for a reference naming anything
        -- but exactly one player, LifeTotal's arity and for its reason -- "your
        -- devotion" is what every printing asks, and a table's worth of devotions
        -- is an aggregation choice rather than a sum -- save a planar "your", the
        -- planar team's (yoursOf): Nyx's chaos counts the permanents the team
        -- controls.
        --
        -- CONTROL off the injected view rather than off Game.zoneMembers, which
        -- slices the shared battlefield by OWNER: rule 110.2 is what the rule asks
        -- and the two come apart (Count.controlledMatching carries the same note).
        -- The COST comes off the same view, so CR 707.2's copiable mana cost is
        -- honoured -- a Clone of a red creature contributes its copied {R} and not
        -- the {U} its own card prints (data/scenarios/devotion/). A permanent the
        -- projection cannot describe contributes nothing, as do CR 202.1b's
        -- costless ones -- a land, a token.
        --
        -- CR 700.5a's layer bound is met by what this arm reads rather than by
        -- the view it is handed: a mana cost, a controller and Filter.devotionBonus,
        -- which only copy, control and text-changing effects write, so a bounded
        -- and a finished view give one answer. The bonus comes off the copiable
        -- player abilities, which no layer-6 removal empties -- Altar of the
        -- Pantheon's ruling 2020-01-24, proven by
        -- data/scenarios/devotion/altar-of-the-pantheon-still-raises-devotion-after-losing-its-abilities.json.
        -- Projection.conditionHolds hands a static ability's gate a view through
        -- that ability's own layer without its own parts, which keeps a
        -- devotion-gated continuous effect from reading its own output.
        Quantity.Devotion (Devotion.MkDevotion ref counted) -> case yoursOf playersOf ref of
          Just pids ->
            let colors = case counted of
                  DevotionColors.Listed listed -> listed
                  -- CR 608.2d: a ChooseQuality earlier in the same resolution
                  -- wrote the source's choice (Nyx, Hotel of Fears).
                  DevotionColors.SourceChosen -> Filter.sourceChosenColors context
             in Just (Foldable.sum (fmap (\pid -> devotionOf viewOf colors pid gs) pids))
          _ -> Nothing
        -- CR 700.8a: the size of that player's party, Devotion's arity and
        -- control-off-the-view for Devotion's reasons. See partySizeOf.
        Quantity.PartySize ref -> case playersOf ref of
          Just [pid] -> Just (partySizeOf viewOf pid gs)
          _ -> Nothing
        -- CR 122.1's OBJECT reading, through the injected view exactly as the Power
        -- arm above is -- so this arm never learns whether it is looking at a live
        -- projection or a CR 608.2h snapshot, and Projection.viewWithLastKnown is what
        -- answers Promising Duskmage's "if it had a +1/+1 counter on it" for a creature
        -- CR 400.7 has already deleted.
        --
        -- Filter.counters rather than Object.counters: reading the object directly
        -- would work while it lived and answer nothing at all once it died, which is
        -- the whole case this arm exists for.
        --
        -- A kind the map does not hold answers 0 rather than Nothing, the convention
        -- Object.counters and the PlayerCounters arm above both keep. The outer Nothing
        -- means the VIEW could not describe the object -- it is gone and nothing was
        -- filed under its id.
        Quantity.ObjectCounters kind -> fmap (toInteger . Map.findWithDefault 0 kind . Filter.counters) mView
        -- CR 122.1 without the kind: the SUM over every kind the object carries, off the
        -- same field and the same view the arm above reads, so CR 608.2h answers this one
        -- for a gone object too. An object with no counters at all sums to 0, which is the
        -- answer "it had no counters on it" wants rather than a Nothing.
        Quantity.ObjectCountersOfAnyKind -> fmap (toInteger . Foldable.sum . Filter.counters) mView
        -- CR 122.6: the amount Filter.CountersMovedThisTurn asks is positive, off the
        -- same view, so an InHistory member reads its one placement (Iridescent
        -- Hornbeetle's "for each +1/+1 counter you've put").
        Quantity.CountersMovedThisTurn motion kind -> fmap (toInteger . Filter.countersMoved context motion kind) mView
        -- CR 123.6d off the view, ObjectCounters' posture.
        Quantity.LettersOnNameStickers letters ->
          fmap
            ( \v ->
                toInteger
                  ( Foldable.sum
                      ( do
                          StickerContent.Name w <- Foldable.toList (Filter.stickers v)
                          pure (NameWords.letterCount letters w)
                      )
                  )
            )
            mView
        Quantity.NameStickers test ->
          fmap
            ( \v ->
                toInteger
                  ( Foldable.length
                      ( do
                          StickerContent.Name w <- Foldable.toList (Filter.stickers v)
                          Monad.guard (passesNameStickerTest (Filter.sourceChosenNumber context) test w)
                          pure w
                      )
                  )
            )
            mView
        Quantity.PowerOfStickers ->
          fmap
            ( \v ->
                Foldable.sum
                  ( do
                      StickerContent.PowerToughness pt <- Foldable.toList (Filter.stickers v)
                      pure (PowerToughnessSticker.power pt)
                  )
            )
            mView
        Quantity.ToughnessOfStickers ->
          fmap
            ( \v ->
                Foldable.sum
                  ( do
                      StickerContent.PowerToughness pt <- Foldable.toList (Filter.stickers v)
                      pure (PowerToughnessSticker.toughness pt)
                  )
            )
            mView
        -- The designation as a 0/1, off the same view ObjectCounters reads -- so CR
        -- 608.2h's last known information answers for an object that is gone, which is
        -- what rule 702.112a's intervening "if" needs on resolution, and what CR 701.37a's
        -- and Repeat Offender's clause conditions need on theirs.
        --
        -- Nothing only where the view cannot describe the object at all, exactly as
        -- Power and ObjectCounters have it: an object nobody designated is not renowned,
        -- which is an answer.
        Quantity.HasDesignation d -> fmap (\view -> if Set.member d (Filter.designations view) then 1 else 0) mView
        -- CR 701.37c: the value X had as the permanent became monstrous, read back by
        -- another ability of that same permanent -- HasDesignation's arm above with the
        -- number in place of the 0/1. A mark set with no number reads 0, which is what
        -- every designation but a "Monstrosity X" is.
        Quantity.DesignationValue d -> fmap (toInteger . Map.findWithDefault 0 d . Filter.designationValues) mView
        Quantity.StoredResultsOfSameValue -> fmap (toInteger . greatestOfOneValue . Filter.storedResults) mView
        Quantity.ItsDieResult -> fmap (maybe 0 toInteger . Filter.dieResult) mView
        -- CR 717.2d is applied HERE and nowhere else: a permanent with no level reads
        -- as level 1 for every rule and effect that asks, so the default belongs at the
        -- one read rather than in the field Filter.classLevel reports.
        Quantity.ClassLevel -> fmap (toInteger . ClassLevel.defaulted . Filter.classLevel) mView
        -- CR 702.143c's "if this spell was foretold" as a 0/1, off the view: the
        -- object it reads is the RESOLVING SPELL, which is still on the stack while
        -- its own clause conditions are gated (Parun.Engine.Resolve.gateHolds).
        Quantity.WasForetold -> fmap (\view -> if Set.member ExileMark.Foretold (Filter.exileMarks view) then 1 else 0) mView
        -- CR 702.104b's yes-or-no as a 0/1, WasForetold's arm above in every
        -- respect. The object it reads is the PERMANENT the tribute creature is,
        -- which the card's own enters trigger asks about at CR 603.4 and again at
        -- CR 608.2a.
        Quantity.TributeWasPaid -> fmap (\view -> if Filter.tributePaid view then 1 else 0) mView
        -- CR 702.33e's "if it was kicked", CR 702.33f's "kicked with its [A]
        -- kicker", CR 702.33c's count and CR 702.157a's "for each time", which are
        -- one read: how many times the designated costs were declared, zero for one
        -- the spell's controller declined and for one the card does not print.
        Quantity.TimesPaid designator -> fmap (toInteger . Keyword.timesPaid payer designator . Filter.paidCosts) mView
        -- CR 601.2b / 400.7d: was the candidate this object was cast for
        -- offered by a keyword the designator names -- a family, or one
        -- instance (CR 702.152b)? Off the view, WasForetold's read. An ability
        -- a copy effect brought is linked to no payment for its object's own
        -- instance (CR 607.5), TimesPaid's reason above; the scenario
        -- cr-607-5-a-turncoat-kunoichi-sneaked-then-made-a-copy-of-karai-returns-the-card-to-hand
        -- proves it.
        Quantity.CastUsing designator -> fmap (\view -> if Foldable.any (\keyword -> Keyword.designatesCast designator keyword && castLinked keyword) (Filter.castUsing view) then 1 else 0) mView
        -- CR 107.4h's third sentence as a 0/1, WasForetold's arm in every respect --
        -- including the object it reads, which for Berg Strider is the PERMANENT the
        -- spell became (CR 400.7d) and for Forsworn Paladin is the CR 602.2a ability
        -- object an AgainstSlot aimed it at.
        --
        -- A CLASSIFICATION of the mana and never an effect's identity: what the view
        -- reports is Parun.Types.ProductionTag, the closed half of what a unit carries,
        -- and this arm asks it for one member.
        Quantity.TagWasSpent tag -> fmap (\view -> if Map.member tag (Filter.manaSpentTagColors view) then 1 else 0) mView
        -- CR 107.4h conjoined with CR 202.2 over ONE unit: Boreal Outrider's "if
        -- {S} of any of that spell's colors was spent to cast it". The colours the
        -- view reports beside the tag are the units that carried it, so a
        -- non-empty intersection with the object's own colours is the rule read
        -- straight; snow mana that is colourless (CR 106.1b) meets no colour and
        -- answers 0, as does snow mana of a colour the object is not.
        --
        -- A CLASSIFICATION like the arm above, one axis wider: a production tag
        -- and a colour, never an effect's identity.
        Quantity.TagWasSpentOfOwnColor tag -> fmap (\view -> if Set.disjoint (Map.findWithDefault Set.empty tag (Filter.manaSpentTagColors view)) (Filter.colors view) then 0 else 1) mView
        Quantity.ChosenColorsItIs -> fmap (toInteger . Set.size . Set.intersection (Filter.sourceChosenColors context) . Filter.colors) mView
        -- Nothing for an undefined choice (CR 607.5a), which `determine` makes 0
        -- in a CDA's calculation (CR 107.2, 208.2a).
        Quantity.ChosenNumber Nothing -> fmap toInteger (Filter.sourceChosenNumber context)
        -- CR 608.2d: one player's own number for the source, under the
        -- reader's acquisition (CR 607.5); Nothing where the reference names
        -- no one player or they chose none.
        Quantity.ChosenNumber (Just ref) -> case (playersOf ref, Filter.source context) of
          (Just [pid], Just src) -> toInteger <$> (Game.choiceWithLastKnown Chosen.NumberBy (Count.readerAcquisition context src gs) src gs >>= Map.lookup pid)
          _ -> Nothing
        -- CR 607.5: under the acquisition the object has now, so a copy counts
        -- only the types noted for the copied ability
        -- (docs/decisions/a-type-noted-for-an-earlier-copy-of-volos-journal-is-not-counted.md).
        Quantity.ChosenSubtypes -> fmap (\oid -> maybe 0 (toInteger . Foldable.length) (Game.choiceWithLastKnown Chosen.Subtype (Count.readerAcquisition context oid gs) oid gs)) mOid
        -- CR 607.2e: what the reader's own pair noted (CR 607.5), Nothing where
        -- it noted nothing (CR 607.5a), which a comparison reads as False and a
        -- life gain as none.
        Quantity.NotedNumber NoteReading.Latest -> case Filter.source context >>= (\x -> Game.noteUnder (Count.readerAcquisition context x gs) x gs) of
          Just (Noted.NotedNumber n) -> Just n
          _ -> Nothing
        -- CR 607.1 / 109.5: the running total for the one player named, so a
        -- new controller reads none of what the old one lost (Soulgorger
        -- Orgg).
        Quantity.NotedNumber (NoteReading.TotalFor ref) -> case (playersOf ref, Filter.source context >>= (\x -> Game.noteUnder (Count.readerAcquisition context x gs) x gs)) of
          (Just [pid], Just (Noted.NotedTally tally)) -> Map.lookup pid tally
          _ -> Nothing
        -- CR 607.2e / 607.5: only what the ability the source has now noted,
        -- so a permanent that becomes a copy again starts over.
        Quantity.NotedNumber NoteReading.GreatestThisTurn -> do
          src <- Filter.source context
          let acquisition = Count.readerAcquisition context src gs
          noted <- Map.lookup src (Turn.keyedThisTurn Set.union TurnRegisters.notedThisTurn gs)
          Set.lookupMax (Set.map snd (Set.filter ((== acquisition) . fst) noted))
        -- CR 702.191a's amount, the arm above's read one field over and a COUNT
        -- rather than a 0/1: rule 702.191a's "the amount of mana spent to cast that
        -- spell". Zero for a spell cast for no mana, which is an ordinary answer.
        Quantity.ManaSpent part -> case part of
          ManaSpent.Total -> fmap (toInteger . Foldable.length . Mana.unwrap . Filter.manaSpent) mView
          -- CR 601.2h / 400.7d: Catharsis's "if {W}{W} was spent to cast it" off
          -- the whole payment, Soul Burn's "the amount of {B} spent on X" off
          -- the mana the payer spent on X (Object.manaSpentOnX), 0 where none
          -- was. A unit counts by the type it IS, not one a spend-as-though
          -- clause let it pay as (CR 609.4b).
          ManaSpent.OfType manaType portion _ ->
            let spentOn = case portion of
                  CostPortion.TotalCost -> Filter.manaSpent
                  CostPortion.OnX -> Filter.manaSpentOnX
             in fmap (toInteger . Foldable.length . filter ((== manaType) . ManaUnit.manaType) . Mana.unwrap . spentOn) mView
          -- CR 601.2h / 106.1a: Converge's count, a SET of colours so two mana of
          -- one colour count once and colourless (CR 106.1b) counts none.
          ManaSpent.Colors -> fmap (toInteger . Set.size . ManaSymbolText.colorsOf . Filter.manaSpent) mView
          -- CR 106.3 / 601.2h: Bat Colony's "for each mana from a Cave spent to
          -- cast it", a COUNT of the units carrying the tag where TagWasSpent
          -- asks only whether one did. A classification, never an effect's
          -- identity.
          ManaSpent.Tagged tag -> fmap (toInteger . Foldable.length . filter (Set.member tag . ManaUnit.tags) . Mana.unwrap . Filter.manaSpent) mView
        -- CR 111.6's status as a 0/1, WasForetold's arm in every respect. Filter.token
        -- rather than Game.isToken: reading the object directly answers False for an
        -- id naming nothing, which is the whole case this arm exists for; see #1102.
        Quantity.WasToken -> fmap (\view -> if Filter.token view then 1 else 0) mView
        -- CR 508.1k's combat fact as a 0/1, WasToken's arm in every respect --
        -- including the reader, since a creature that has died is out of
        -- TurnRegisters.combat as well as out of GameState.objects, and
        -- Parun.Types.LastKnown.attacking is what makes this arm answer at all.
        Quantity.WasAttacking company ->
          let attacked view = case company of
                Nothing -> Filter.attacking view
                Just among -> Set.member among (Filter.attackingAlone view)
           in fmap (\view -> if attacked view then 1 else 0) mView
        -- CR 509.1g's other half of the declaration, the arm above in every
        -- respect, reading Parun.Types.LastKnown.blocking through the same view.
        Quantity.WasBlocking company ->
          let blocked view = case company of
                BlockCompany.AnyCompany -> Filter.blocking view
                BlockCompany.Alone -> Filter.blockingAlone view
           in fmap (\view -> if blocked view then 1 else 0) mView
        -- CR 509.1h's other side of that same declaration, and a LOOK-BACK rather
        -- than the arm above's snapshot read: off the log for the object the
        -- quantity is aimed at (Game.wasBlockedThisTurn), DamageDealtThisTurn's
        -- posture. Fyndhorn Druid is the reader.
        --
        -- Not Filter.blockStatus and not a Parun.Types.LastKnown field, which is what
        -- rule 509.1h's last sentence rules out: a creature stays blocked after
        -- every blocker leaves combat, and a snapshot taken as it dies has lost the
        -- blockers CR 400.7 already deleted along with it.
        Quantity.WasBlockedThisTurn -> fmap (\oid -> if Game.wasBlockedThisTurn gs oid then 1 else 0) mOid
        -- CR 702.51c off the cast's own record rather than over the board, so a
        -- convoker that has since left still counts (Knight-Errant of Eos). A
        -- permanent still entering is asked as the spell it is becoming (CR
        -- 400.7d, Scratch.enteringSpells), since its move is not logged yet;
        -- the scenario ancient-imperiosaur-enters-with-two-counters-per-convoker
        -- proves it.
        Quantity.Convokers ->
          let asCast oid = Map.findWithDefault oid oid (Scratch.enteringSpells (GameState.scratch gs))
           in fmap (\oid -> toInteger (Set.size (Count.convokersOf (asCast oid) (fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs)))))) mOid
        -- CR 702.30a's window as a 0/1 -- echo's intervening "if", read of the
        -- ability's own source at both CR 603.4 and CR 608.2a.
        --
        -- Off the BOARD rather than off the view, DamageDealtThisTurn's posture
        -- and for its reason: the answer relates an OBJECT to a PLAYER, and a view
        -- of the one carries no name for the other. CR 603.3a is why the player is
        -- named at all -- rule 702.30a's "you" is the controller the ability had
        -- when it triggered, not whoever holds the permanent when it resolves.
        --
        -- controlClockOf is what makes the question answerable for a permanent that
        -- left in response: CR 400.7 deletes the incarnation the clock lived on, and
        -- CR 608.2h's record is where it still is.
        Quantity.ControlGained ControlWindow.SinceLastUpkeep ref -> case (playersOf ref, mOid) of
          (Just [pid], Just oid) -> Just (if Map.lookup pid (controlClockOf gs oid) == Just ControlClock.SinceLastUpkeep then 1 else 0)
          _ -> Nothing
        -- The same question over the turn, Erg Raiders' "unless it came under
        -- your control this turn": off the turn's LOG rather than the clock, which
        -- an upkeep advances, and keyed by id, so it answers for a source that
        -- left in response (CR 608.2i). The view supplies only the controller an
        -- entrant that never changed hands entered under.
        Quantity.ControlGained ControlWindow.ThisTurn ref -> case (playersOf ref, mOid) of
          (Just [pid], Just oid) -> Just (if controlGainedThisTurn gs pid oid (mView >>= Filter.controller) then 1 else 0)
          _ -> Nothing
        -- CR 305.1 / 601.2a as a 0/1. CR 400.7 gives the played card a new id,
        -- and a slot captured before the play still names the old one, which
        -- GameState.cardsPlayed keys too. Off the BOARD for
        -- ControlGained's reason: it relates an object to a
        -- player.
        Quantity.PlayedBy ref -> case (playersOf ref, mOid) of
          (Just [pid], Just oid) -> Just (if Map.lookup oid (GameState.cardsPlayed gs) == Just pid then 1 else 0)
          _ -> Nothing
        -- CR 120.1's damage by the other side of each event, read off the event
        -- log for the object the quantity is aimed at (Game.damageDealtThisTurn)
        -- rather than off its view:
        -- CR 608.2i is what makes the question answerable at all for a creature CR
        -- 400.7 has deleted, and the log survives the death where the object does not.
        --
        -- "This turn" and not "as it died", which is the design call this arm settles:
        -- the printed clause says this turn, and CR 120.6's regeneration and CR 120.3d's
        -- wither and infect are three boards where the damage that was dealt is no
        -- longer marked on the creature that took it.
        --
        -- The source filter judges each source as CR 120.1's event captured it
        -- as the damage was dealt (Filter.dealtByView, CR 608.2h), with the
        -- tallied object as the evaluated one (Blazing Effigy's "other
        -- sources") and the surrounding effect's recipient as HeldByRecipient's
        -- player (Grothama, All-Devouring's "sources they controlled").
        --
        -- A Count.InHistory member has no object, only its snapshot, so the
        -- tallied id is the snapshot's: Temple of Power totals each red source's
        -- noncombat damage off the sources the log saw deal it.
        --
        -- The recipient players are judged over every seat (historyPlayersOf), so
        -- Vessel of the All-Consuming's "that player" is the seat its trigger
        -- stamped. data/scenarios/vessel-of-the-all-consuming-*.json prove it.
        Quantity.DamageDealtThisTurn (ObjectDamage.MkObjectDamage direction by kind to extent excess) -> do
          recipients <- traverse historyPlayersOf to
          let judged = context {Filter.evaluated = mOid, Filter.evaluatedView = mView}
              -- One source's dealings to one recipient over the turn add up:
              -- docs/decisions/whether-one-sources-damage-to-one-recipient-adds-up-over-the-turn.md.
              reading dealings = case extent of
                DamageExtent.Overall -> Foldable.sum dealings
                DamageExtent.GreatestPair -> Foldable.foldl' max 0 dealings
              -- CR 120.10: each batch's excess, added up over the turn:
              -- docs/decisions/whether-excess-damage-adds-up-over-the-turn.md.
              measure = if excess then DamageEvent.excess else DamageEvent.amount
              dealtTo ev = Foldable.all (\pids -> Foldable.any (\x -> Foldable.elem x pids) (Recipient.playerOf (DamageEvent.target ev))) recipients
              admits ev = Foldable.all (== DamageEvent.kind ev) kind && Foldable.all (Filter.matches judged (Filter.dealtByView ev)) by && dealtTo ev
          fmap (toInteger . reading . Game.damageDealtThisTurn direction measure admits gs) (Foldable.asum [mOid, mView >>= Filter.identity])
        -- CR 508.3b: how many of that player's opponents they declared attacked this
        -- combat phase. LifeTotal's arm in shape -- live, one player only, resolved
        -- through the same playersOf, and Nothing for a reference naming
        -- anything but exactly one player, since "whose opponents?" has no sum.
        --
        -- Read off Combat.declaredAttackedBy, that player's share of
        -- Combat.declaredAttacked -- under the shared team turns option a
        -- teammate's attack is not "you attacked" (CR 805.10c) -- and NOT
        -- Combat.attacked, which is the reason Combat.declaredAttacked exists: CR
        -- 508.4 says a creature put onto the battlefield attacking never
        -- "attacked", for trigger events AND effects, and rule 702.121a's is an
        -- effect.
        --
        -- Nor Combat.declaredAttackedThisStep, its step-scoped twin: melee's words are
        -- "this combat", which CR 511.3's span matches and CR 500.1's does not. The two
        -- coincide for every melee trigger printed -- CR 508.2b puts the trigger on the
        -- stack in the step the declaration happened in -- so the fields are apart
        -- because the two rules ask different questions, not because a card tells them
        -- apart today.
        --
        -- NO liveness test on the players counted, deliberately: the record is what the
        -- rule asks about, so an opponent who has since left the game (CR 800.4) still
        -- counts, as does one whose attacker is no longer in combat. That is why this
        -- does not go through Count.playersFor's Opponent arm, which folds only
        -- Game.stillPlaying.
        --
        -- An EMPTY record answers 0 rather than Nothing: no attack declared is an
        -- answered question, and outside a combat phase the cleared record (CR 511.3)
        -- says the same thing. What is unanswered is only the reference.
        --
        -- AttackWindow.ThisTurn reads the turn's log instead, which CR 511.3 does not
        -- clear and an additional combat phase (CR 500.8) adds to: battlefront's
        -- "opponents you attacked this turn" (Korok, Liberated Rage).
        Quantity.OpponentsAttacked window ref -> case playersOf ref of
          Just [pid] ->
            let attacked = case window of
                  AttackWindow.ThisCombat -> Map.findWithDefault Set.empty pid (Combat.declaredAttackedBy (TurnRegisters.combat (GameState.turn gs)))
                  AttackWindow.ThisTurn -> Game.attackedThisTurnBy gs pid
             in Just (toInteger (Foldable.length (filter (attackedOpponent (Game.teams gs) pid) (Set.toList attacked))))
          _ -> Nothing
        -- CR 508.1a / 608.2i: how many creatures that player has declared as attackers
        -- this turn -- rule 207.2c's raid, compared against 1. OpponentsAttacked's arm
        -- in arity: Nothing for a reference naming anything but exactly one player,
        -- since "whose attack?" has no sum. Tallied's in footing: a fold over
        -- TurnRegisters.events, whose extent Engine.beginTurnOf's clearing makes
        -- "this turn".
        --
        -- The LOG and not Combat.declaredAttackers, which CR 511.3 clears at the end of
        -- combat -- so the postcombat main phase, where every raid trigger this answers
        -- is checked, would read an empty record. Game.attackersDeclaredThisTurn is the
        -- fold, so a second reader cannot drift from this one.
        --
        -- An EMPTY log answers 0 rather than Nothing, as Tallied's does.
        -- What is unanswered is only the reference.
        Quantity.AttackersDeclaredThisTurn ref -> case yoursOf playersOf ref of
          Just pids -> Just (toInteger (Foldable.sum (fmap (Game.attackersDeclaredThisTurn gs) pids)))
          _ -> Nothing
        -- CR 508.1a / 506.4: Combat.declaredAttackers, which keeps an attacker
        -- that has since left the battlefield and never holds one CR 508.4 put
        -- onto it attacking. Always a number: no object or player is read.
        Quantity.AttackersDeclaredThisCombat ->
          Just (toInteger (Set.size (Combat.declaredAttackers (TurnRegisters.combat (GameState.turn gs)))))
        -- CR 508.1a / 509.1a as a 0/1, PlayedBy's footing: an object related to a
        -- player, read off the player's window (Game.declarationWindow).
        Quantity.DeclaredDuring during declarations ref -> case (playersOf ref, mOid) of
          (Just [pid], Just oid) -> Just (if Game.declaredDuring gs during declarations pid oid then 1 else 0)
          _ -> Nothing
        -- CR 508.1b / 800.4i: AttackersDeclaredThisTurn's footing, over each
        -- attacker's own last turn rather than this one. The attackers are the
        -- history roster, Tallied's.
        Quantity.AttackersInTheirLastTurn attackers ref -> case (historyPlayersOf attackers, playersOf ref) of
          (Just pids, Just [pid]) -> Just (toInteger (Game.attackersInTheirLastTurn gs pids pid))
          _ -> Nothing
        -- CR 608.2i: how many times the players the reference names did what the
        -- tally names during the turn it names, SUMMED -- Heliod, the Warped
        -- Eclipse's "each card your opponents have drawn this turn". The history
        -- roster, LifeChanged's: CR 800.4i finds an action taken by a player who
        -- has since left the game.
        -- An EMPTY record answers 0 rather than Nothing: nobody having discarded is
        -- an answered question. What is unanswered is only the reference.
        Quantity.Tallied tally ref ->
          fmap (Foldable.sum . fmap (\pid -> tallied viewOf context tally pid gs)) (historyPlayersOf ref)
        -- CR 119.3 / 608.2i: how much life the players the tally names gained or lost
        -- during the turn it names, SUMMED -- a live fold over that turn's log
        -- (Game.turnLog). Summed rather than asked of one player, so "an opponent
        -- lost life last turn" (Feast on the Fallen) is this over opponents compared
        -- against 1, the amounts being positive.
        --
        -- The AMOUNTS are summed where the discard tally counts events, the printed
        -- sentence asking how much life rather than how many gains. A loss counts
        -- whatever was gained after it, and damage counts as its loss (Feast on the
        -- Fallen's rulings, 2014-07-18; CR 120.3a).
        --
        -- The players are judged over every seat, departed ones included
        -- (Count.historyPlayersFor): an opponent who lost life and then left the game
        -- still lost it (CR 800.4i; Skewer the Critics' ruling, 2024-01-12; Florian,
        -- Voldaren Scion's, 2021-09-24). Game.lifeChangedAmong is the fold spectacle
        -- shares.
        --
        -- An EMPTY log answers 0 rather than Nothing, as Tallied's does.
        -- What is unanswered is only the reference.
        Quantity.LifeChanged tally -> case historyPlayersOf (LifeTally.player tally) of
          Just pids -> Just (toInteger (Game.lifeChangedAmong (LifeTally.direction tally) (Game.turnLog (LifeTally.turn tally) (Filter.windowPlayer (LifeTally.turn tally) context) gs) (\x -> Foldable.elem x pids)))
          Nothing -> Nothing
        -- CR 120.1 / 608.2i: how many of the players this reference names were dealt
        -- damage during the turn the tally names. LifeChanged's arm in footing -- a
        -- live fold over that turn's log (Game.turnLog) -- and
        -- IsMonarch's in arity: the question is asked of each named player separately, so
        -- a reference naming several is answered by counting them rather than by asking
        -- "whose?". Furious Spinesplitter's "for each opponent who" is that count, and
        -- rule 702.54a's bloodthirst is the same count compared against 1, which
        -- Parun.Engine.Replacement.admitsEntry's Bloodthirst arm now asks.
        --
        -- The PLAYERS are counted and not the events, which is why this filters the
        -- player list rather than the log: two bolts at one opponent is one opponent.
        --
        -- The history roster, LifeChanged's: an opponent dealt damage who has since
        -- left the game still counts (CR 800.4i; Tymna the Weaver's ruling).
        --
        -- An EMPTY log answers 0 rather than Nothing, as Tallied's does.
        -- What is unanswered is only the reference.
        --
        -- The kind narrows the log to CR 510.2's combat damage where a card says
        -- so -- Tymna the Weaver's "opponents that were dealt combat damage".
        --
        -- The turn reaches back to the last one where a card says so -- Command the
        -- Stage's "an opponent was dealt noncombat damage last turn" -- or over every
        -- turn since the perspective's own last one, Marchesa, Resolute Monarch's
        -- "since your last turn" (Game.turnLog).
        Quantity.PlayersDealtDamage tally ->
          let dealt = DamageTally.dealt tally
           in case historyPlayersOf (DealtDamage.recipient dealt) of
                Nothing -> Nothing
                Just pids -> Just (toInteger (Foldable.length (filter (wasDealtDamage (DamageTally.turn tally) (DealtDamage.kind dealt) (DealtDamage.by dealt)) pids)))
        -- CR 120.1 / 608.2i: how much damage in total the players this reference names
        -- were dealt this turn -- rule 702.54b's "the total damage your opponents have
        -- been dealt this turn", which Parun.Engine.Event's Bloodthirst arm asks with
        -- PlayerRelation.Opponent.
        --
        -- SUMS the seats where the arm above counts them, which is the whole difference
        -- between rule 702.54a's threshold and rule 702.54b's X: three damage to one
        -- opponent and two to another is two opponents there and five here.
        --
        -- Same log, same CR 120.3a recipient, same roster (Chandra's Incinerator's
        -- ruling) and the same empty-log answer of 0; only the reference is ever
        -- unanswered. `by` asks what each source was as it dealt the damage
        -- (Reverse Polarity's scenarios; Admiral Beckett Brass's ruling, "checks what
        -- happened earlier in the turn").
        Quantity.DamageDealtToPlayersThisTurn tally -> case historyPlayersOf (DealtDamage.recipient tally) of
          Nothing -> Nothing
          Just pids -> Just (toInteger (Foldable.sum (fmap (Game.damageDealtToPlayerThisTurn (DealtDamage.kind tally) (DealtDamage.by tally) gs) pids)))
        -- CR 601.2i / 608.2i: how many spells that player cast during the turn the
        -- tally names, folded off that turn's log (Game.turnLog), TheirLastTurn
        -- read as each tallied player's own. LifeTotal's arm in
        -- ARITY -- one player's tally, so a reference naming several answers "whose?"
        -- rather than a sum.
        --
        -- Every printed reading reaches this arm through Aggregation.Greatest over
        -- Scope.OverPlayers, whose candidate arrives as PlayerRef.Candidate -- "no
        -- spells were cast last turn" is that maximum compared to 0, and "a player cast
        -- two or more spells last turn" and Ertai's Scorn's "an opponent cast two or
        -- more spells this turn" the same maximum compared to 2. Summing the seats
        -- would answer those wrongly when two players cast one spell each.
        -- Arboria's sums one seat, the defending player, so its Total is theirs.
        --
        -- An ABSENT entry answers 0 rather than Nothing, as Tallied's
        -- empty log does: nobody having cast is an answered question. What is
        -- unanswered is only the reference.
        --
        -- The history roster, LifeChanged's: a spell cast by a player who has since
        -- left the game was still cast (CR 800.4i).
        Quantity.SpellsCast tally -> case yoursOf historyPlayersOf (SpellTally.player tally) of
          Just pids -> Just (toInteger (Foldable.sum (fmap (\pid -> Map.findWithDefault 0 pid (Game.castsPerPlayer (Game.turnLog (SpellTally.turn tally) (Filter.windowPlayer (SpellTally.turn tally) context {Filter.recipient = Just pid}) gs))) pids)))
          _ -> Nothing
        -- CR 701.26a's taps, CR 508.1a's declarations, CR 702.140d's mutations and
        -- CR 701.19a's regenerations counted off the log of the turns named (Game.turnLog), WasBlockedThisTurn's
        -- look-back. Keyed by id, so CR 400.7's new object starts again at 0, and a
        -- merged permanent, the object it was (CR 731.2c), keeps its count.
        Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.BecameTapped which) -> fmap (Game.timesIn (Game.turnLog which (Filter.windowPlayer which context) gs) Game.tappedOf) mOid
        Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.Attacked which) -> fmap (Game.timesIn (Game.turnLog which (Filter.windowPlayer which context) gs) Game.declaredAttackerOf) mOid
        Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.Mutated which) -> fmap (Game.timesIn (Game.turnLog which (Filter.windowPlayer which context) gs) Game.mutatedOf) mOid
        Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.Regenerated which) -> fmap (Game.timesIn (Game.turnLog which (Filter.windowPlayer which context) gs) Game.regeneratedOf) mOid
        -- CR 903.8's tally of the commander this object is, which CR 903.3
        -- keys by card, so it survives CR 400.7; the window is this game
        -- (Parun.EffectLintSpec's tally-window lint).
        Quantity.TimesHappened (TimesHappened.MkTimesHappened Happening.CastFromCommandZone _) -> fmap (\oid -> toInteger (Commander.timesCastFromCommandZone oid gs)) mOid
        -- CR 608.2n / 608.2i: how many times the ability this evaluation is aimed at
        -- has resolved during the turns named, activated or triggered, folded off
        -- their log (Game.turnLog).
        --
        -- Keyed on the object's SOURCE (Game.sameAbility) and not on its id, which is the whole of CR
        -- 707.10b's third sentence: a copy of an ability carries the original's
        -- Source (Resolve.Effect.copyOnStackOf), so the two resolutions land on one
        -- key. Keying on the id would file them apart, and CR 400.7 would file two
        -- activations or firings of one permanent's ability apart as well.
        --
        -- The LIVE object first, which is the ordinary read: rule 608.2n ceases the
        -- ability at the END of its resolution, so it is still on the stack while its own
        -- clauses run. Snapshots.stackArchive behind it is a REGRESSION FENCE rather than
        -- a proved line: the object asked is the one resolving, still live, and an
        -- ability Game.cease filed there would answer under its own Source, the same
        -- key.
        --
        -- Always a number where the aim has a source, never Nothing: an ability that has
        -- resolved no times is 0, which is an answered question. Nothing only where the
        -- evaluation is aimed at no object at all, or at an id naming nothing --
        -- EnteredThisTurn's posture. An object that is not an ability reads 0, no other
        -- Source being a key in this log.
        --
        -- A COPY of the ability answers off its OWN id, CR 707.10's last sentence making
        -- it an ability of its own: Resolve.Effect's CopyStackObject arm re-stamps CR
        -- 602.2a's thisAbility slot, so the read still lands on an object once the
        -- original has been countered out from under it. data/scenarios/copy's CR
        -- 707.10b Stifle cases prove that, once this read's archive fence is off
        -- too.
        --
        -- ACTIVATED counts CR 602.2's log instead, TurnRegisters.activationsThisTurn,
        -- by the source object and the ability as activated: every activation of
        -- this ability of this object this turn, the one resolving and any still on
        -- the stack included, read as the effect is applied (CR 608.2h); a copy
        -- reads its original's, having the same source (CR 707.10b). A
        -- triggered ability reads 0. data/scenarios'
        -- dragon-whelp scenarios are what prove it.
        --
        -- Unprinted: an activation count over any window but this turn, which
        -- reads this turn's regardless; Parun.EffectLintSpec's "no card writes a
        -- tally window nothing prints" keeps it out of card data.
        Quantity.TimesHappened (TimesHappened.MkTimesHappened (Happening.ToAbility act) which) -> do
          oid <- mOid
          obj <- Foldable.asum [Game.lookupObject oid gs, Map.lookup oid (Snapshots.stackArchive (GameState.snapshots gs))]
          pure . toInteger $ case act of
            AbilityAct.Resolved ->
              Foldable.length (filter (Game.sameAbility (Object.source obj)) (Maybe.mapMaybe (Game.abilityResolved . LoggedEvent.event) (Foldable.toList (Game.turnLog which (Filter.windowPlayer which context) gs))))
            AbilityAct.Activated -> case Object.source obj of
              Source.OfAbility activated ->
                let this past =
                      ObjectSnapshot.object (PastActivation.source past) == ActivatedAbilitySource.source activated
                        && PastActivation.ability past == Just (ActivatedAbilitySource.ability activated)
                 in Foldable.length (filter this (Foldable.toList (Turn.activationsThisTurn gs)))
              _ -> 0
        -- CR 602.2 / 608.2i: the turn's activations by those players, off the same
        -- log, each asked of its source as the activation began (Count.pastView)
        -- and of the ability (Count.activationMeets). The snapshot is what answers
        -- The Chain Veil's ruling that a planeswalker gone from the battlefield
        -- still counts. Absent activations are 0, an answered question; only the
        -- reference can go unanswered, SpellsCast's posture.
        -- data/scenarios/the-chain-veil proves the count.
        Quantity.ActivationsThisTurn tally -> case historyPlayersOf (ActivationsThisTurn.activator tally) of
          Just pids@(_ : _) ->
            let counts past =
                  Foldable.elem (PastActivation.activator past) pids
                    && Filter.matches context (Count.pastView (PastActivation.source past)) (ActivationsThisTurn.source tally)
                    && Count.activationMeets (ActivationsThisTurn.criteria tally) past
             in Just (toInteger (Foldable.length (filter counts (Foldable.toList (Turn.activationsThisTurn gs)))))
          _ -> Nothing
        -- CR 706.1 / 608.2i: off TurnRegisters.rollsThisTurn, keyed as
        -- TimesHappened's Resolved count is, by the Source of the ability this
        -- is aimed at, which a zone change renews (CR 400.7); a copy shares it
        -- (docs/decisions/whether-a-copy-of-an-ability-rolls-for-this-ability.md).
        -- The roller is CR 109.5's "you", the activating player, so a new
        -- controller compares only their own rolls. "Other" leaves out every
        -- roll of the asking resolution, which no printing words two of.
        -- data/scenarios' free-range-chicken scenarios prove it, and
        -- cr-707-10b-a-copy-of-free-range-chicken-s-ability-rolls-for-that-ability
        -- the copy.
        Quantity.RollTotalsThisTurn tally -> do
          oid <- mOid
          obj <- Foldable.asum [Game.lookupObject oid gs, Map.lookup oid (Snapshots.stackArchive (GameState.snapshots gs))]
          pids <- historyPlayersOf (RollTotalsThisTurn.roller tally)
          total <- recur (RollTotalsThisTurn.total tally)
          let earlier past =
                Game.sameAbility (PastRoll.ability past) (Object.source obj)
                  && PastRoll.resolution past /= oid
                  && Foldable.elem (PastRoll.roller past) pids
                  && PastRoll.total past == total
          pure (toInteger (Foldable.length (filter earlier (Foldable.toList (Turn.tallyThisTurn TurnRegisters.rollsThisTurn gs)))))
        -- CR 700.4 / 702.69a: how many permanents, of any controller, were put into
        -- a graveyard from the battlefield this turn. The arm above's log fold with
        -- no keying on the evaluation's own object: rule 702.69a counts the whole
        -- turn, where rule 702.40a counts only what came before the spell -- and
        -- TurnRegisters.events is cleared at turn handoff, which is the whole of "this
        -- turn".
        --
        -- A TOKEN counts: CR 111.7 puts it into the graveyard before CR 704.5d
        -- removes it, so the move is logged like any other.
        --
        -- Always a number, never Nothing: the fold answers for an evaluation aimed
        -- at no object at all, nothing here being read off one.
        Quantity.PermanentsDiedThisTurn ->
          Just (toInteger (Foldable.length (Count.historyViews viewOf context gs (EventShape.MovedBetween (MovedBetween.MkMovedBetween Zone.Battlefield Zone.Graveyard)) (fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))))))
        -- CR 615.5: off the game-long tally, the log being cleared before a next
        -- end step on a later turn can read it. Nothing aimed at no source.
        Quantity.DamagePreventedThisWay ->
          fmap (\printer -> toInteger (Map.findWithDefault 0 printer (GameState.damagePreventedBy gs))) (Filter.source context)
        -- CR 607.2a: AgainstExiledPile's pile over the whole game, so nothing is
        -- read off the cards. Nothing aimed at no source.
        Quantity.CardsExiledWithSource ->
          fmap (\src -> toInteger (Set.size (Game.everExiled (Filter.reader context) (Count.readerAcquisition context src gs) ExiledPile.OwnAbilities src gs))) (Filter.source context)
        -- CR 702.185c: how many spells, by any player, were cast this turn for the
        -- cost that keyword family offers. PermanentsDiedThisTurn's log fold,
        -- reading the tag the cast event copied off Object.castUsing: by now the
        -- spell has usually left the stack, and CR 400.7 left nothing to ask.
        --
        -- Always a number, never Nothing, for the arm above's reason.
        Quantity.SpellsCastUsingThisTurn family ->
          let paidWith event = (Keyword.familyOf =<< SpellWasCast.castUsing =<< Game.castOf event) == Just family
              casts = filter paidWith (fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs)))
           in Just (toInteger (Foldable.length (Count.historyViews viewOf context gs (EventShape.SpellCast CastWindow.ThisTurn) casts)))
        -- CR 608.2i: always a number, never Nothing, for PermanentsDiedThisTurn's
        -- reason.
        Quantity.InstructedThisTurn acts -> Just (toInteger (Game.instructedThisTurn acts gs))
        -- CR 500.1: how many times that step or phase has begun this turn, off
        -- the turn's log (Turn.phasesBegun). Always a number, never Nothing, for
        -- PermanentsDiedThisTurn's reason.
        Quantity.PhasesBegunThisTurn selector -> Just (toInteger (Turn.phasesBegun selector gs))
        -- CR 100.6a / 730.1a: how many subgames have begun this match. Read off the
        -- stored tally and not the log, PermanentsDiedThisTurn's arm's opposite on
        -- that point: TurnRegisters.events is cleared at turn handoff and a subgame
        -- outlives it, and CR 730.1b keeps the subgame's own log out of this one
        -- entirely.
        --
        -- Always a number, never Nothing: nothing here is read off an object, so an
        -- evaluation aimed at none still answers, and a match with no subgame is 0.
        Quantity.SubgamesThisMatch -> Just (toInteger (MatchScope.subgamesThisMatch (GameState.match gs)))
        -- CR 309.7 / 903.8 / 701.54c: that player's game-long tally. LifeTotal's
        -- arm in ARITY -- one player's tally, so a reference naming several
        -- answers "whose?" rather than a sum -- and in SOURCE: read straight off
        -- the player, because the log GameEvent.PlayerActed goes into is cleared
        -- at every turn handoff.
        --
        -- LIVE, which is what CR 611.3a needs: Gloom Stalker's "as long as
        -- you've completed a dungeon" is re-asked by Projection.conditionHolds
        -- on every projection, so the double strike appears in the same settle
        -- that CR 704.5t removed the dungeon in.
        --
        -- An ABSENT player answers 0 rather than Nothing, as SpellsCast's absent
        -- entry does: having completed none is an answered question. What is unanswered
        -- is only the reference.
        Quantity.Recorded record ref -> case playersOf ref of
          Just [pid] -> Just (maybe 0 (recordOf record) (Map.lookup pid (GameState.players gs)))
          _ -> Nothing
        -- CR 309.7 asked of ONE dungeon, the arm above's shape in arity, source and
        -- liveness: 1 if that player's completed names hold this one and 0 if not.
        --
        -- A 0\/1 rather than a Bool because Quantity is a number; the threshold that
        -- turns it into Acererak the Archlich's "if you haven't" is the Comparison's.
        Quantity.CompletedDungeon (CompletedDungeon.MkCompletedDungeon ref name) -> case playersOf ref of
          Just [pid] ->
            let completed = maybe Set.empty Player.completedDungeonNames (Map.lookup pid (GameState.players gs))
             in Just (if Set.member name completed then 1 else 0)
          _ -> Nothing
        -- CR 905.2b off Player.draftNotes, Recorded's arm in arity and
        -- source. A copy entering under another player reads its controller's
        -- notes, which are none if they drafted none (Lurking Automaton's and
        -- Cogwork Grinder's rulings of 2014-05-29).
        Quantity.DraftNotes (DraftNoteTally.MkDraftNoteTally ref name fold) -> case playersOf ref of
          Just [pid] ->
            let noted = do
                  DraftNote.Number n <- Foldable.toList (maybe Seq.empty (Map.findWithDefault Seq.empty name . Player.draftNotes) (Map.lookup pid (GameState.players gs)))
                  pure n
                folded = case fold of
                  NoteFold.Total -> Foldable.sum noted
                  NoteFold.Highest -> Foldable.foldr max 0 noted
             in Just (toInteger folded)
          _ -> Nothing
        -- CR 903.4 / 702.124c off Commander.commanderColorIdentity, which reads
        -- each commander's printed card (CR 903.4a); Nothing without a commander
        -- is CR 903.4f's undefined, so a comparison reading it holds nowhere.
        Quantity.CommanderColors (CommanderColors.MkCommanderColors ref colors) -> case playersOf ref of
          Just [pid] -> fmap (toInteger . Set.size . Set.intersection colors) (Commander.commanderColorIdentity pid gs)
          _ -> Nothing
        -- CR 400.7 / 608.2i read as a 0/1: did the object this evaluation is aimed at
        -- enter the battlefield this turn?
        --
        -- BlockersBeyond's arm in shape -- read LIVE off game state rather than
        -- through the injected view, an entry being an event and not a characteristic --
        -- and Tallied's in extent: Engine.beginTurnOf clears the log at
        -- the turn handoff, so "this turn" is the log's own reach and nothing here names
        -- a window. LIVE matters for CR 611.3a -- Projection.conditionHolds
        -- re-asks this every time the projection is taken, so the hexproof goes
        -- away at the handoff rather than at whatever moment a snapshot had
        -- been captured.
        --
        -- Game.enteredBattlefieldChange and not a Scope.InHistory count: that arm matches a
        -- Filter against the event's characteristic snapshot, where this asks whether one
        -- particular id is the entrant.
        --
        -- An object that entered TWICE this turn (blinked and returned) is still 1 rather
        -- than a tally: CR 400.7 makes the second arrival a new object with a new id, so
        -- only the current incarnation's own entry can match.
        --
        -- Nothing only for an evaluation aimed at no object -- a member of an
        -- Aggregation.Greatest over Scope.InHistory. A permanent that did not enter this
        -- turn is 0, which is a number and not a failure.
        Quantity.EnteredThisTurn ->
          fmap
            (\oid -> if Game.enteredThisTurn oid gs then 1 else 0)
            mOid
        -- CR 901.11b as a 0/1: the turn's GameEvent.TurnedUpOffDeck naming this
        -- object and a player the reference names -- Unyaro's "if you
        -- planeswalked to Unyaro this turn". The id is the face-up card's,
        -- which turning it up keeps (Parun.Engine.Planechase.turnUp), so a plane
        -- walked away from and back to is a new object only once CR 311.6 has
        -- made it one.
        Quantity.PlaneswalkedTo ref -> case (playersOf ref, mOid) of
          (Just pids, Just oid) -> Just (if Foldable.any (walkedTo pids oid . LoggedEvent.event) (Turn.eventsThisTurn gs) then 1 else 0)
          _ -> Nothing
        -- CR 400.7 / 400.3 read as a 0/1: did the object this evaluation is aimed at
        -- enter the battlefield out of the named player's copy of the named zone?
        --
        -- EnteredThisTurn's arm with the origin zone tested as well, so its whole
        -- haddock carries over -- the live read off TurnRegisters.events, the log's own
        -- extent standing in for "this turn", and the keying on ZoneChange.object.
        --
        -- WHOSE copy is the entrant's OWNER: CR 400.3 sends a card to its owner's copy
        -- of a per-player zone, so the graveyard it left was its owner's. That is read
        -- through the INJECTED VIEW rather than off the board: CR 603.4 re-checks an
        -- intervening "if" on resolution, by which time the entrant may be gone, and
        -- Event.interveningHolds and Stack's re-check both inject
        -- Projection.viewWithLastKnownAnywhere so CR 608.2h still answers. A view that
        -- cannot describe the object at all is Nothing, which Condition.holds collapses
        -- to False. That view has to answer the OWNER as well as the characteristics,
        -- which is what LastKnown.owner is for.
        --
        -- CR 608.2i is why the log read is the rule and not a convenience: an entry is a
        -- completed action, and a check needing information about one finds its object
        -- wherever it now is so long as it takes no action on it -- which this clause,
        -- whose effect acts elsewhere, does not. So the second check can never answer
        -- differently from the first, and what a board can observe is that it reads the
        -- LOG. Breathless Knight proves it in Parun.ConditionSpec: kill the entrant with
        -- the trigger on the stack and the +1/+1 counter still lands.
        --
        -- The clause is a printed FAMILY, not a card or two: Scryfall
        -- o:/(was|were) cast from|you cast it from/ o:entered, unique=cards,
        -- 2026-08-31, nine printings, of which eight state it as an intervening "if"
        -- (Fblthp, the Lost is the ninth, whose "if" opens a second sentence and so is
        -- ordinary English by CR 603.4's own parenthetical; nothing prints the older
        -- "entered the battlefield from" wording). The narrower o:"entered from"
        -- returns eight and misses Twilight Diviner, whose clause reads "entered or
        -- were cast from a graveyard".
        --
        -- Archfiend's Vessel is the one member whose clause and whose effect name the
        -- SAME object, which is exactly why it cannot observe this: a Vessel that left
        -- the battlefield fails CR 603.6's find and makes no Demon whichever way the
        -- re-check answered. Every other member reads the ENTRANT and acts elsewhere --
        -- Grist, Voracious Larva transforms Grist, Kotis, Sibsig Champion and
        -- Breathless Knight put counters on themselves, Celes, Rune Knight puts one on
        -- each creature you control, Extraordinary Journey draws you a card, Twilight
        -- Diviner copies one of the entrants, Prized Amalgam returns its own card -- so
        -- killing the entrant between the two checks tells a log read from a live-board
        -- one.
        Quantity.EnteredFrom inZone -> do
          oid <- mOid
          pids <- playersOf (InZone.player inZone)
          owner <- Filter.owner =<< viewOf oid
          let entered = Foldable.any (\zc -> ZoneChange.from zc == InZone.zone inZone) (entriesOf oid)
          pure (if Foldable.elem owner pids && entered then 1 else 0)
        -- CR 601.2a / 400.3 read as a 0/1: was the object this evaluation is aimed at
        -- cast, by a player the payload's `caster` names, out of a copy of the zone its
        -- `from` names, if it names one?
        --
        -- Two hops rather than one, because CR 400.7 puts a whole object between the
        -- cast and the entry: the spell the card became is ZoneChange.departed of the
        -- stack-to-battlefield entry, and GameEvent.SpellCast files the zone under that
        -- id (Parun.Types.SpellWasCast.zone). Nothing else records it -- the permanent
        -- has no memory of the spell's origin.
        --
        -- THREE questions the rules distinguish, answered off TWO references: whose
        -- copy of the zone, who owns the card, and who cast the spell. The first two
        -- are one question by CR 400.3, which puts a card only in its OWNER's library,
        -- hand or graveyard, and CR 400.1's shared zones can only take
        -- PlayerRef.Relative AnyPlayer (Parun.Codec.InZone.undividedShared) where both conjuncts
        -- go vacuous; that pair is `from`, read exactly as EnteredFrom reads its own.
        -- CR 601.2a's caster is `caster`, and it really does come apart from the other
        -- two: Tinybones, the Pickpocket casts a nonland permanent card out of the
        -- graveyard of the player it damaged, so Breathless Knight's "you cast it from
        -- A graveyard" is Relative You over Relative AnyPlayer's graveyards and its two halves
        -- disagree on that board. Fblthp, the Lost's agentless "was cast from your
        -- library" constrains them the other way round.
        --
        -- All three conjuncts are PROVED there rather than fenced, which is what one
        -- reference could not do: Parun.ConditionSpec's ForeignGraveyardCast reads one
        -- such cast with three cards at once, and each conjunct is the only thing
        -- answering for one of them -- the Knight's counter for the zone, the Vessel's
        -- absent Demon for the owner, and bob's Prized Amalgam arming nothing for the
        -- caster.
        --
        -- An object that reached the battlefield any OTHER way answers 0 rather than
        -- Nothing, `spells` coming up empty: a permanent put there by an effect was not
        -- cast at all, which is an answered question and the disjunct's other half
        -- (EnteredFrom) is what covers it.
        -- CR 601.2i: read on the board the source spell became cast on
        -- (Projection.withCastBoard frames it). An object never cast, a spell
        -- copy included, answers 0: Draconic Roar's ruling of 2015-02-25 has a
        -- copy's caster get no bonus for controlling a Dragon.
        Quantity.AsCast inner -> Filter.asCast context inner
        Quantity.WasCastFrom castFrom -> do
          oid <- mOid
          -- An absent zone constrains neither the zone nor its owner (CR 603.4).
          zoneOwners <- traverse (playersOf . InZone.player) (CastFrom.from castFrom)
          casters <- playersOf (CastFrom.caster castFrom)
          owner <- Filter.owner =<< viewOf oid
          -- CR 400.7d's "as it resolved": the arrival must be the spell's own
          -- resolution, so a countered card Desertion put onto the battlefield
          -- instead reads as not cast.
          let spells =
                do
                  GameEvent.Moved m <- fmap LoggedEvent.event (Foldable.toList (Turn.eventsThisTurn gs))
                  let zc = Moved.change m
                  Monad.guard (ZoneChange.object zc == oid)
                  Monad.guard (ZoneChange.from zc == Zone.Stack)
                  Monad.guard (ZoneChange.to zc == Zone.Battlefield)
                  Monad.guard (Moved.duringResolution m)
                  pure (ZoneChange.departed zc)
              castFromZone cast =
                Foldable.elem (SpellWasCast.spell cast) spells
                  && Foldable.all (\inZone -> SpellWasCast.zone cast == Just (InZone.zone inZone)) (CastFrom.from castFrom)
                  && Foldable.elem (SpellWasCast.player cast) casters
                  && Foldable.all (\n -> ordinalOf cast == Just n) (CastFrom.ordinal castFrom)
              -- CR 601.2i: the caster's own casts this turn up to and
              -- including this one, which castsBefore's position fixes, so a
              -- spell cast later in the turn does not move it.
              ordinalOf cast =
                fmap
                  ((1 +) . Natural.length . filter ((== SpellWasCast.player cast) . SpellWasCast.player))
                  (Game.castsBefore (SpellWasCast.spell cast) gs)
              wasCast = Foldable.any (maybe False castFromZone . Game.castOf . LoggedEvent.event) (Turn.eventsThisTurn gs)
          pure (if Foldable.all (Foldable.elem owner) zoneOwners && wasCast then 1 else 0)
        -- CR 509.1g: how many creatures are blocking the object this
        -- evaluation is aimed at, less the skipped count, floored at 0 -- one for rule
        -- 702.23a's "beyond the first", none for Gang of Elk's "each creature
        -- blocking it". A blocked creature whose blockers have all left reads 0
        -- either way, which is why the skip is a parameter and not a + 1.
        --
        -- Read LIVE off Combat.blockers rather than through the injected view, combat
        -- being game state rather than a characteristic -- so an object CR 608.2h would
        -- answer for still answers here while the declaration stands. What fixes the
        -- number in time is the CALLER: Projection.freezeQuantities evaluates this as
        -- the ability resolves, which is CR 702.23b's "calculated only once per combat".
        --
        -- Nothing only for an evaluation aimed at no object -- a member of an
        -- Aggregation.Greatest over Scope.InHistory. An object nobody blocked is in no
        -- entry of the map and answers 0, which is a number and not a failure.
        --
        -- Only blockers still on the battlefield count: CR 506.4 removes one that
        -- leaves from combat, which Game.ceaseCombat prunes from the set. The
        -- scenario gang-of-elk-stays-5-4-when-its-blockers-leave is the proof.
        Quantity.BlockersBeyond skipped ->
          fmap
            ( \oid ->
                let blocking = Map.findWithDefault Set.empty oid (Combat.blockers (TurnRegisters.combat (GameState.turn gs)))
                 in max 0 (toInteger (Set.size blocking) - toInteger skipped)
            )
            mOid
        -- CR 702.184c: Power's arm, with the substitution asked first. `perspective`
        -- is CR 109.5's "you" of the ability being resolved -- its controller (CR
        -- 113.8), unmoved by the re-aiming arms (AgainstSlot,
        -- AgainstExiledPile), which only ever repoint `mOid`/`mView`, and unmoved
        -- by whoever controls the stationing permanent
        -- NOW: Tapestry Warden's ruling gates on the station ability's controller
        -- controlling the Warden as it resolves. grantedToController walks the
        -- battlefield through the same `viewOf` every other arm reads, so a snapshot
        -- caller (CR 608.2h) answers False rather than reaching for a live board it was
        -- never handed.
        --
        -- Without the substitution, the tapped creature's own TapsCounting
        -- grants for station, where the ability's source matches the grant's
        -- filter (Parun.Engine.Keyword.tapCountsOn), raise the power through
        -- Parun.Engine.Keyword.tapsCounted, crew's reader (Sulu, Heroic
        -- Helmsman). With it, they go unread
        -- (docs/decisions/whether-a-station-power-multiplier-raises-a-toughness-stationer.md).
        Quantity.StationMeasure ->
          let substitutes = maybe False (grantedToController viewOf gs ControllerGrant.StationsUsingToughness) (Filter.perspective context)
              greater = case (mView >>= Filter.toughness, mView >>= Filter.power) of
                (Just t, Just p) -> t > p
                _ -> False
              paying permanent = maybe False (\station -> Filter.matches context station permanent) (Filter.source context >>= viewOf)
              counts = foldMap (Keyword.tapCountsOn paying TapKeyword.Station . Filter.tapCounts) mView
           in if substitutes && greater
                then mView >>= Filter.toughness
                else Keyword.tapsCounted counts (mView >>= Filter.power) (mView >>= Filter.toughness)
        -- CR 702.179d / 109.5: the grant as StationMeasure reads it, for the
        -- perspective's player. Parun.Engine.Speed's belowMaxSpeed is the one
        -- author, and both of CR 603.4's checks hand it the trigger's controller.
        Quantity.ControllerGranted grant ->
          fmap (\you -> if grantedToController viewOf gs grant you then 1 else 0) (Filter.perspective context)

-- CR 702.184c / 702.179d: does `you` control ANY permanent giving them that
-- grant -- Modification.GrantsController's read, folded to the per-player
-- question Quantity.StationMeasure and Quantity.ControllerGranted ask. False
-- for a caller whose `viewOf` cannot see the battlefield (a snapshot's own
-- rebuild): both rules ask about a LIVE grant, and that caller has no live
-- board to walk.
grantedToController :: Count.ViewOf -> GameState.GameState -> ControllerGrant.ControllerGrant -> PlayerId.PlayerId -> Bool
grantedToController viewOf gs grant you =
  Foldable.any
    (maybe False (\v -> Filter.controller v == Just you && Set.member grant (Filter.controllerGrants v)) . viewOf)
    (Set.toList (GameState.battlefield gs))

-- Is this declared attack an attack on one of that player's OPPONENTS? CR 506.3
-- gives three things a creature can attack and rule 702.121a counts only the
-- first: attacking an opponent's planeswalker or a battle they protect is not
-- attacking that opponent, which melee's own ruling states outright.
--
-- CR 102.3's opponents, the reading Parun.Types.PlayerScope.Related Opponent and
-- Count.playersFor already share: every player not on that player's team, which
-- at two seats (CR 102.2) and in a free-for-all (CR 806.1) is every other player.
attackedOpponent :: Teams.Teams -> PlayerId.PlayerId -> AttackTarget.AttackTarget -> Bool
attackedOpponent teams pid target = case target of
  AttackTarget.OfPlayer other -> Teams.areOpponents teams pid other
  AttackTarget.OfPlaneswalker _ -> False
  AttackTarget.OfBattle _ -> False

-- CR 107.1 / 107.1a: one number divided by another, as an integer, rounded the
-- way the card says. `div` floors and `negate . div (negate x)` is its ceiling,
-- so both directions mean the neighbouring integer rather than "away from zero"
-- -- see Parun.Types.Rounding, which is where that reading is argued.
--
-- A divisor of 0 or less answers 0. The one that reaches it is Fireball's count
-- of the targets still legal as it resolves, and with none there is no
-- recipient to read the share (Fireball's ruling: no damage is dealt).
divide :: Rounding.Rounding -> Integer -> Integer -> Integer
divide rounding n d
  | d <= 0 = 0
  | otherwise = case rounding of
      Rounding.Down -> div n d
      Rounding.Up -> negate (div (negate n) d)

-- CR 107.1: a calculation over its operands' values. Times is integral on both
-- sides, so nothing rounds, nor does Exponentiation over a nonnegative
-- exponent; a negative one would make a fraction CR 107.1a has the card round,
-- no card prints one, and it reads 0 here. Negate has no floor here, CR
-- 107.1b's "zero is used instead" being NonNegative's or the readers' to apply.
calculate :: Arithmetic.Arithmetic Integer -> Integer
calculate arithmetic = case arithmetic of
  Arithmetic.Plus (Plus.MkPlus a b) -> a + b
  Arithmetic.Quotient (Quotient.MkQuotient rounding a d) -> divide rounding a d
  Arithmetic.Times (Times.MkTimes factor a) -> factor * a
  Arithmetic.Exponentiation (Exponentiation.MkExponentiation b e)
    | e < 0 -> 0
    | otherwise -> b ^ e
  Arithmetic.Negate a -> negate a
  Arithmetic.NonNegative a -> max 0 a

-- CR 208.2a, last sentence: an undeterminable number is 0, including inside a
-- calculation. TOTAL where evaluate is partial -- an Integer, never a Maybe.
--
-- The recursion through Plus is what "inside a calculation" buys, and it is not
-- the same answer as substituting at the top: Tarmogoyf's printed 1+* is 1 when
-- its count cannot be determined, because it is the COUNT that becomes 0 and
-- not the sum. Every Parun.Types.Arithmetic calculation descends for that one
-- reason -- but only Plus's descent changes an answer on its own. Half of CR
-- 208.2a's substituted 0 is 0 whichever way it rounds, so Malignus, whose whole
-- CDA is a Quotient, reads 0 with no opponents either way; a multiple of that 0 is
-- 0 as well, and no printed characteristic-defining P/T contains a Negate at
-- all. Those three descents are consistency rather than a card's behaviour -- a
-- Times wrapping a Plus would differ, and no printed box holds one.
--
-- SCOPED TO THE CHARACTERISTIC-DEFINING ABILITY, as CR 208.2a is: the caller is
-- Projection.applyCharacteristicPT, which layer 7a runs for an object in any
-- zone (CR 604.3 makes the ability function in all zones), and every other reader
-- of a quantity keeps evaluate's Nothing, but a condition and a resolution,
-- whose missing power or toughness reads 0 at the Measure arm
-- (Filter.zeroMissingPowerToughness).
--
-- It does NOT descend into a Count, and does not need to: an undeterminable
-- count IS the number CR 208.2a is talking about, so the 0 goes in whole here.
-- A Greatest or Total over an empty or undeterminable set is already 0 there
-- (CR 107.2, Parun.Engine.Count.aggregate).
determine :: Count.ViewOf -> Filter.Context -> GameState.GameState -> ObjectId.ObjectId -> Quantity.Quantity -> Integer
determine viewOf context gs oid = determineWith (evaluate viewOf context gs oid)

-- determine with the evaluator INJECTED, which is the whole of what determine
-- does with its four board arguments. The second caller is
-- Parun.Engine.Resolve.Common.bakeTokenCharacteristics, which has to evaluate a created
-- token's box against the CREATING object (Quantity.evaluateFor's two ids) and so
-- cannot reach the one-id evaluate above.
determineWith :: (Quantity.Quantity -> Maybe Integer) -> Quantity.Quantity -> Integer
determineWith eval quantity = case quantity of
  Quantity.Arithmetic arithmetic -> calculate (fmap (determineWith eval) arithmetic)
  _ -> Maybe.fromMaybe 0 (eval quantity)

-- CR 107.3m: substitute the value of X that was announced for the SPELL that
-- became this permanent into a quantity an enters-the-battlefield replacement
-- effect reads -- "if an object's enters-the-battlefield triggered ability or
-- replacement effect refers to X, and the spell that became that object as it
-- resolved had a value of X chosen for any of its costs, the value of X for that
-- ability is the same as the value of X for that spell". Protean Hydra's "this
-- creature enters with X +1/+1 counters on it" is the pool's reader.
--
-- A SUBSTITUTION at the entry site rather than a fallback inside
-- evaluateAgainst's InSlot arm, because rule 107.3m states the exception and its
-- limit in one sentence: "although the value of X for that permanent is 0". A
-- fallback would answer the announcement everywhere the permanent is asked --
-- for an activated ability of its own, where that same clause says 0.
--
-- Cost.substituteX's twin, one type over. The descent is Star.substituteStar's, for
-- the same reason: a composed quantity (1 + X) is still a reader of X -- proved
-- by the scenario banquet-guests-enters-with-twice-the-announced-x. No
-- descent into Count -- its per-member quantity is read against ANOTHER object,
-- so an X inside it would be that object's and not this entry's -- nor into
-- AgainstSlot or AgainstExiledPile, which re-aim the fold the same way.
substituteAnnouncedX :: Natural.Type.Natural -> Quantity.Quantity -> Quantity.Quantity
substituteAnnouncedX n quantity = case quantity of
  Quantity.InSlot slot | slot == Binding.variableX -> Quantity.Literal (toInteger n)
  Quantity.Arithmetic arithmetic -> Quantity.Arithmetic (fmap (substituteAnnouncedX n) arithmetic)
  Quantity.AtMost atMost -> Quantity.AtMost (fmap (substituteAnnouncedX n) atMost)
  _ -> quantity

-- QuantitySlot.slots split by WHICH HALF of the binding the read is of: the
-- subset it reports that names an OBJECT. Exactly the AgainstSlot arms, which aim an inner
-- number at the object a slot names and reach Filter.soleInSlot to find it --
-- and that declines a slot naming several rather than picking one of them
-- (Binding.onlyOne's doctrine), so such a read is damaged by a plural slot.
--
-- The difference from QuantitySlot.slots is the InSlot arm, which reads the
-- slot's AMOUNT (Binding.amountOf, see evaluateAgainst above) and reaches
-- soleInSlot on no road at all. Parun.Types.SlotName is one flat namespace,
-- so a card MAY name an amount slot what a plural target slot is named;
-- classifying that read as a singular OBJECT read is what would reject such a
-- card for a reason that is not about it; see #2774. Resolve.quantitySlots is where the two halves are rejoined,
-- as presence for the D4 dataflow lint and arity for the count lint.
--
-- Parun.Engine.Children's slot visitor at SlotArity.One, which is the arity it
-- reports AgainstSlot's slot at and no other slot's: WasBound names an object
-- slot too, but asks only whether it is bound and reaches soleInSlot on no
-- road, so a plural slot does not damage it.
objectSlots :: Quantity.Quantity -> Set.Set SlotName.SlotName
objectSlots =
  Const.getConst
    . Children.quantityChildren
      (Children.descendingQuantities (Const.Const . objectSlots))
        { Children.slot = \arity slot -> Const.Const (if arity == SlotArity.One then Set.singleton slot else Set.empty)
        }

-- CR 603.3b: is QuantitySlot.slots the WHOLE of what evaluating this quantity
-- reads off the resolving object's bindings? It is not wherever
-- QuantitySlot.nestedRefs finds a read that names a slot -- a nested PlayerRef that reads one, or a scope that
-- names one outright. Resolve.slotsAreExhaustive is the sole caller and carries
-- the whole account.
slotsAreExhaustive :: Quantity.Quantity -> Bool
slotsAreExhaustive = Foldable.all (either playerRefIsSlotless (const False)) . QuantitySlot.nestedRefs

-- Only InSlot names a slot; the other three are answered from the evaluation
-- context alone (Resolve.playerRefSlots says the same thing as a set).
playerRefIsSlotless :: PlayerRef.PlayerRef -> Bool
playerRefIsSlotless ref = case ref of
  -- The exclusion names a slot, so this reads one -- InSlot's answer, even though
  -- the slot decides who is left OUT rather than who is in.
  PlayerRef.EachPlayerExcept _ -> False
  -- The arm above's answer, for its reason.
  PlayerRef.EachOpponentExcept _ -> False
  -- InSlot's answer: the perspective is named by a slot.
  PlayerRef.RelativeToBound _ _ -> False
  PlayerRef.Relative _ -> True
  PlayerRef.InSlot _ -> False
  -- InSlot's answer: this reads a slot too, and every one of them.
  PlayerRef.EachInSlot _ -> False
  -- The baked half names its player outright, so it reads no slot at all. A card
  -- cannot write one (Parun.CardSpec's sweep), so this arm is only ever reached
  -- through a stored Expiry.While.
  PlayerRef.Specific _ -> True
  -- The fold's candidate names no slot either: it is read off the view the fold
  -- hands the evaluation, never off a binding.
  PlayerRef.Candidate -> True
  -- InSlot's answer, and for its reason: the slot is a TARGET slot, which
  -- Resolve.Slots.quantitySlots reports by folding nestedRefs.
  PlayerRef.HolderOfBound {} -> False
  -- The arm above's answer, for its reason.
  PlayerRef.HoldersOfBound {} -> False
  -- The arm above's answer: the object is named by a slot.
  PlayerRef.OwnersOfExiledBy _ _ -> False
  -- The arm above's answer: the object is named by a slot.
  PlayerRef.PlayerHostOfBound _ -> False
  -- The arm above's answer: the attacker is named by a slot.
  PlayerRef.AttackedByBound _ _ -> False
  PlayerRef.DefendingPlayerOfBound _ -> False
  -- Specific's answer: the baked half names its object outright.
  PlayerRef.HolderOfObject _ _ -> True
  -- The reference it wraps' answer, whose slots it reads as the grant applies.
  PlayerRef.AtGrant inner -> playerRefIsSlotless inner
  -- The arm above's answer: the object is named by a slot.
  PlayerRef.ChosenPlayerOfBound _ _ -> False
  -- InSlot's answer again: the player attacked is named by a slot.
  PlayerRef.Attacking _ -> False
  -- A fact about the board, Relative's answer: no slot is read.
  PlayerRef.Superlative _ -> True
  PlayerRef.InRole _ -> True
  PlayerRef.Neighbor _ -> True
  PlayerRef.LostTheGame -> True
  -- Slotless when every part is.
  PlayerRef.Together refs -> Foldable.all playerRefIsSlotless refs

-- CR 611.2b: replace every PlayerRef.InSlot this quantity names with the baked
-- PlayerRef.Specific arm, off the players the resolution's bindings name, and
-- every HolderOfBound reading the slot's own object with the baked HolderOfObject, off the
-- objects they name. What
-- makes a "for as long as" condition that says "that player" answerable AFTER
-- its resolution: Parun.Engine.Expiry.arm bakes as the duration begins, so the
-- stored condition names a seat rather than a slot on an object whose bindings
-- the sweep cannot reach. Parun.Engine.Filter.bakeBound is the same move for a
-- target slot's atoms, and carries the argument for baking over threading.
--
-- The atom is LEFT STANDING when the environment names no player (or object) for the slot,
-- which is bakeBound's posture there too: Count.playersFor then answers Nothing
-- for it, Condition.holds collapses that to False, and CR 611.2b's duration
-- never starts -- rather than starting on a reference nothing can resolve.
--
-- Every PlayerRef and Scope through Parun.Engine.Children, so a new arm
-- carrying either is baked without an arm here. Every Filter the quantity
-- nests too: a Count's (Rootwater Matriarch's "that creature is enchanted"),
-- an activation tally's and a linked card's criterion (Filter.bakeBound).
bakeBound :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName ObjectId.ObjectId -> Quantity.Quantity -> Quantity.Quantity
bakeBound players objects =
  let go =
        Identity.runIdentity
          . Children.quantityChildren
            (Children.descendingQuantities (Identity.Identity . go))
              { Children.player = Identity.Identity . bakePlayerRef players objects,
                Children.scope = Identity.Identity . QuantitySlot.mapScope (bakePlayerRef players objects),
                Children.nest = Identity.Identity . Filter.bakeBound players (fmap Set.singleton objects) Map.empty (const Nothing)
              }
   in go

-- The player a per-player instruction is CURRENTLY applying to, substituted for
-- Parun.Types.PlayerRef.Candidate -- Shahrazad's "each player who doesn't win the
-- subgame loses half THEIR life", where the number is read against each payer's
-- own life total as the effect resolves rather than computed once and shared.
--
-- Candidate is the reference a card writes for "whichever player this reading is
-- aimed at", and Parun.Engine.Count answers it inside a Scope.OverPlayers fold off
-- the candidate's view. An effect applying to a set of players is the same
-- question with no view to hand, so it is answered by substitution instead --
-- which is exactly bakeBound's move, one reference over.
--
-- A nested Count's SCOPE is substituted and its PER-MEMBER QUANTITY is not, which
-- is why its member visitor is left alone. The two halves ask different questions:
--
--   * a scope names whose copy of a per-player zone the fold reads (CR 400.1) --
--     Nature's Resurgence's "each creature card in THEIR graveyard" is that
--     reference, and Count.playersFor answers a bare candidate with Nothing;
--   * a per-member quantity is read against the member the fold has reached, so
--     substituting this candidate inside would make Malignus' "the highest life
--     total among your opponents" read the recipient's life in every member.
--
-- Control is the question this reference cannot ask: the battlefield is shared
-- (CR 400.1) and Game.zoneMembers slices it by OWNER (see #161), so "each creature
-- THEY CONTROL" is Filter.HeldByRecipient off Filter.Context's recipient
-- instead. Parun.Engine.Resolve.Common.evaluateForRecipient supplies both.
forCandidate :: PlayerId.PlayerId -> Quantity.Quantity -> Quantity.Quantity
forCandidate pid =
  let substitute ref = case ref of
        PlayerRef.Candidate -> PlayerRef.Specific pid
        PlayerRef.EachPlayerExcept _ -> ref
        PlayerRef.EachOpponentExcept _ -> ref
        PlayerRef.RelativeToBound _ _ -> ref
        PlayerRef.Relative _ -> ref
        PlayerRef.InSlot _ -> ref
        PlayerRef.EachInSlot _ -> ref
        PlayerRef.Specific _ -> ref
        PlayerRef.HolderOfBound {} -> ref
        PlayerRef.HoldersOfBound {} -> ref
        PlayerRef.OwnersOfExiledBy _ _ -> ref
        PlayerRef.PlayerHostOfBound _ -> ref
        PlayerRef.AttackedByBound _ _ -> ref
        PlayerRef.DefendingPlayerOfBound _ -> ref
        PlayerRef.HolderOfObject _ _ -> ref
        PlayerRef.AtGrant _ -> ref
        PlayerRef.ChosenPlayerOfBound _ _ -> ref
        PlayerRef.Attacking _ -> ref
        PlayerRef.Superlative _ -> ref
        PlayerRef.InRole _ -> ref
        PlayerRef.Neighbor _ -> ref
        PlayerRef.LostTheGame -> ref
        PlayerRef.Together refs -> PlayerRef.Together (fmap substitute refs)
      go =
        Identity.runIdentity
          . Children.quantityChildren
            Children.leaves
              { Children.term = Identity.Identity . go,
                Children.redirected = Identity.Identity . go,
                Children.player = Identity.Identity . substitute,
                Children.scope = Identity.Identity . QuantitySlot.mapScope substitute
              }
   in go

-- One reference, baked. The whole of the substitution: every arm above funnels
-- through this, so what a slot means is stated once.
bakePlayerRef :: Map.Map SlotName.SlotName PlayerId.PlayerId -> Map.Map SlotName.SlotName ObjectId.ObjectId -> PlayerRef.PlayerRef -> PlayerRef.PlayerRef
bakePlayerRef players objects ref = case ref of
  PlayerRef.InSlot slot -> maybe ref PlayerRef.Specific (Map.lookup slot players)
  -- LEFT STANDING, EachPlayerExcept's posture below and for its reason: this
  -- names a SET and PlayerRef.Specific names one seat, so there is nothing to
  -- bake to. Every scalar this function traverses reads exactly one player, so
  -- the reference answers Nothing baked or not.
  PlayerRef.EachInSlot _ -> ref
  -- LEFT STANDING, as there is nothing to bake TO: PlayerRef.Specific names one
  -- seat and this names the rest of the table. It costs nothing either way,
  -- since every scalar this function traverses reads exactly one player (see
  -- the LifeTotal arm above) and so answers Nothing for this reference baked or
  -- not.
  PlayerRef.EachPlayerExcept _ -> ref
  -- LEFT STANDING, the arm above's posture and for its reason.
  PlayerRef.EachOpponentExcept _ -> ref
  -- LEFT STANDING, EachInSlot's posture and for its reason: a set has no one
  -- seat to bake to.
  PlayerRef.RelativeToBound _ _ -> ref
  PlayerRef.Relative _ -> ref
  PlayerRef.Specific _ -> ref
  -- Nothing to bake: the candidate is supplied by whichever fold is running when
  -- the quantity is evaluated, so a stored condition carrying one still resolves
  -- it the same way. What baking fixes is a reference to the RESOLUTION's
  -- bindings, which this is not.
  PlayerRef.Candidate -> ref
  -- CR 611.2b / 108.3 / 108.4: baked to the OBJECT the slot names rather than
  -- to a seat, since control can change while the stored condition is checked:
  -- the reference keeps asking who controls or owns that object now. LEFT
  -- STANDING where the slot names no one object, InSlot's posture above.
  PlayerRef.HolderOfBound holder Hop.Itself slot -> maybe ref (PlayerRef.HolderOfObject holder) (Map.lookup slot objects)
  -- LEFT STANDING: the host is a board read, and this bake has no board, so a
  -- stored reference names nobody. Scryfall o:"enchanted creature's
  -- controller's", 2026-10-25, no hit: no printing yet counts through it.
  PlayerRef.HolderOfBound _ Hop.Host _ -> ref
  -- LEFT STANDING, EachInSlot's posture and for its reason: a set has no one
  -- object to bake to.
  PlayerRef.HoldersOfBound {} -> ref
  -- LEFT STANDING, HolderOfBound ... Host's posture: the linked exile is a
  -- board read.
  PlayerRef.OwnersOfExiledBy _ _ -> ref
  -- LEFT STANDING, the arm above's posture and for its reason.
  PlayerRef.PlayerHostOfBound _ -> ref
  -- LEFT STANDING, the arm above's posture: what an attacker attacks is a board
  -- read.
  PlayerRef.AttackedByBound _ _ -> ref
  PlayerRef.DefendingPlayerOfBound _ -> ref
  PlayerRef.HolderOfObject _ _ -> ref
  -- LEFT STANDING: baked as its grant applies (Resolve.Common.bakeAtGrant).
  PlayerRef.AtGrant _ -> ref
  -- Unprinted: a stored condition reading the player an object chose, which
  -- standing here answers no one. Parun.AbilitySlotLintSpec's "CR 611.2b no
  -- card writes a chosen player in a stored condition" keeps it out of card
  -- data.
  PlayerRef.ChosenPlayerOfBound _ _ -> ref
  -- LEFT STANDING: the slot this names holds a PLAYER, but what the reference
  -- reads is the live combat record, which no baking can fix in place.
  PlayerRef.Attacking _ -> ref
  -- Nothing to bake: the set is read off the live board, Relative's posture.
  PlayerRef.Superlative _ -> ref
  PlayerRef.InRole _ -> ref
  PlayerRef.Neighbor _ -> ref
  PlayerRef.LostTheGame -> ref
  -- Each part baked as it would be alone.
  PlayerRef.Together refs -> PlayerRef.Together (fmap (bakePlayerRef players objects) refs)

-- | The game-long tally a Quantity.Recorded names, off one player. Commander
-- casts sum every commander's (Commander's Insignia's ruling for a partner
-- pair); a cast in progress is not among them, Cast recording it only after
-- CR 601.2f has priced it.
recordOf :: PlayerRecord.PlayerRecord -> Player.Player -> Integer
recordOf record p = toInteger $ case record of
  PlayerRecord.DungeonsCompleted -> Player.completedDungeons p
  PlayerRecord.CommanderCasts -> Foldable.sum (Player.commanderCasts p)
  PlayerRecord.RingTemptations -> Player.ringTemptations p

-- Does this quantity make the read `wanted` names, anywhere inside it? CR
-- 601.2b's announced X is a Quantity.InSlot naming Binding.variableX (#14
-- retired its dedicated constructor), and either read can sit anywhere inside a
-- quantity rather than only at its root -- so answering needs the same
-- recursion QuantitySlot.slots has, and an equality test against a bare X does
-- not answer it at all.
--
-- Resolve.hasRead asks it "does this card read X?" for the lint that pairs a
-- read against the cost's {X} (CR 107.3, CR 107.3a, CR 118.4), and "does it
-- read the mana spent on X?" for whether the payer is asked which mana that was
-- (Parun.Engine.Cost.recordXShares), and "does it read the total mana spent?"
-- for the same lint's spell whose X only that total, a type's share of it or
-- its colors read (Molten Note, Clay Champion, Chamber Sentry).
-- Vitalizing Cascade's "X plus 3" is the card that needs the recursion for X,
-- Soul Burn's limit inside an AtMost the one for the mana.
--
-- Every nested quantity is asked through Parun.Engine.Children: an operand,
-- a Greatest's per-member number, a payload aimed at another object. Only
-- InSlot's slot is an amount X can be; the other slots are never X.
hasRead :: StaticRead.StaticRead -> Quantity.Quantity -> Bool
hasRead wanted quantity = case quantity of
  Quantity.InSlot slot -> wanted == StaticRead.ReadsX && slot == Binding.variableX
  Quantity.ManaSpent part -> case part of
    ManaSpent.Total -> wanted == StaticRead.ReadsManaSpent
    -- A type read over the whole cost reads the total X's mana is part of
    -- (Bladecoil Serpent's "for each {U}{U} spent to cast it"), never X's
    -- share alone, so the payer is not asked which mana paid X.
    ManaSpent.OfType _ portion _ -> case portion of
      CostPortion.OnX -> wanted == StaticRead.ReadsManaSpentOnX
      CostPortion.TotalCost -> wanted == StaticRead.ReadsManaSpent
    -- The colors of the whole cost's mana, X's among them (Chamber Sentry).
    ManaSpent.Colors -> wanted == StaticRead.ReadsManaSpent
    ManaSpent.Tagged _ -> False
  _ -> Monoid.getAny (Const.getConst (Children.quantityChildren (Children.descendingQuantities (Const.Const . Monoid.Any . hasRead wanted)) quantity))

-- CR 607.2a: the linked pile this quantity reads its number off, where that
-- is all it is, so that an X it defines is undefined while that pile holds no
-- card (Parun.Engine.Cost.undefinedX). A compound answers Nothing, a
-- REGRESSION FENCE: no defined X reads a pile beneath anything.
aimedPile :: Quantity.Quantity -> Maybe ExiledPile.ExiledPile
aimedPile quantity = case quantity of
  Quantity.AgainstExiledPile against -> Just (AgainstExiledPile.pile against)
  _ -> Nothing

-- CR 810.10a: the kinds of player counter this per-player quantity reads off a
-- fold's candidate, when that is all it is, each beside the quantity reading
-- that kind alone, so that a sum over players (Count.evaluate's
-- Scope.OverPlayers arm) counts a team's shared counters once and its members'
-- own ones each. data/scenarios/team/cr-810-10a-mycosynth-fiend-counts-the-opposing-team-s-poison-once.json
-- and cr-810-10a-lumbering-megasloth-counts-a-team-s-poison-once.json prove it.
--
-- A compound answers none, a REGRESSION FENCE: no card sums counters over
-- players through one.
candidateCounters :: Quantity.Quantity -> [(PlayerCounterKind.PlayerCounterKind, Quantity.Quantity)]
candidateCounters quantity = case quantity of
  Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally PlayerRef.Candidate kind) ->
    fmap
      (\one -> (one, Quantity.PlayerCounters (PlayerCounterTally.MkPlayerCounterTally PlayerRef.Candidate (Just one))))
      (countedKinds kind)
  _ -> []

-- CR 122.1: the kinds of player counter a tally counts, every one for Nothing.
countedKinds :: Maybe PlayerCounterKind.PlayerCounterKind -> [PlayerCounterKind.PlayerCounterKind]
countedKinds = maybe [minBound .. maxBound] pure

-- CR 800.4i: does this per-player quantity tally actions players took, so that a
-- fold over players (Count.evaluate's Scope.OverPlayers arm) still finds a player
-- who has left the game? True exactly where evaluateAgainst's own arm reads its
-- reference through historyPlayersOf, so the fold and the arm judge one roster.
-- The departure/cr-800-4i scenarios prove SpellsCast (Daybreak Ranger) and
-- LifeChanged (Savage Gorger).
--
-- A compound tallies where any part does, and a count where it reads the event
-- log: the same scenarios prove AtMost (Azula, Ruthless Firebender) and Count
-- (Ravenous Trap). Nothing observes Arithmetic, whose one tally over players
-- (Arboria) asks only about a defending player, who is still in the game; it
-- follows CR 800.4i all the same.
--
-- Unprinted: a compound mixing a tally with a candidate's current state,
-- which would need that state as it last was once the candidate has left.
--
-- Exhaustive, not over Parun.Engine.Children: a classification, every arm judged by someone reading it.
talliesWhatHappened :: Quantity.Quantity -> Bool
talliesWhatHappened quantity = case quantity of
  Quantity.InSlot _ -> False
  Quantity.Share _ -> False
  Quantity.WasBound _ -> False
  Quantity.BoundCount _ -> False
  Quantity.UniqueVowelsOnSticker _ -> False
  Quantity.VotesReceived _ -> False
  Quantity.Arithmetic arithmetic -> Foldable.any talliesWhatHappened arithmetic
  Quantity.AtMost atMost -> Foldable.any talliesWhatHappened atMost
  Quantity.Count count -> case Count.Type.scope count of
    Scope.InHistory _ -> True
    Scope.InZone _ -> False
    Scope.OverPlayers _ -> False
    Scope.OverBound _ _ -> False
    Scope.InPosition _ _ -> False
    Scope.AsTurnBegan _ -> False
    Scope.Anywhere -> False
  Quantity.Literal _ -> False
  Quantity.Measure _ -> False
  Quantity.Intensity -> False
  Quantity.ManaSymbolCount _ -> False
  Quantity.Star -> False
  Quantity.ManaCount _ -> False
  Quantity.LifeTotal _ -> False
  Quantity.StartingLifeTotal _ -> False
  Quantity.StartingDeckSize _ -> False
  Quantity.Speed _ -> False
  Quantity.IsMonarch _ -> False
  Quantity.Boons _ -> False
  Quantity.HasDaytime _ -> False
  Quantity.HasPlayerDesignation {} -> False
  Quantity.OnEventTeam {} -> False
  Quantity.IsStartingPlayer _ -> False
  Quantity.IsActivePlayer _ -> False
  Quantity.TurnsBegun {} -> False
  Quantity.TurnIs _ -> False
  Quantity.PlayerCounters {} -> False
  Quantity.Devotion {} -> False
  Quantity.PartySize _ -> False
  Quantity.ObjectCounters _ -> False
  Quantity.ObjectCountersOfAnyKind -> False
  Quantity.CountersMovedThisTurn {} -> False
  Quantity.LettersOnNameStickers _ -> False
  Quantity.NameStickers _ -> False
  Quantity.PowerOfStickers -> False
  Quantity.ToughnessOfStickers -> False
  Quantity.HasDesignation _ -> False
  Quantity.DesignationValue _ -> False
  Quantity.StoredResultsOfSameValue -> False
  Quantity.ItsDieResult -> False
  Quantity.ClassLevel -> False
  Quantity.WasForetold -> False
  Quantity.TributeWasPaid -> False
  Quantity.TimesPaid _ -> False
  Quantity.CastUsing _ -> False
  Quantity.TagWasSpent {} -> False
  Quantity.TagWasSpentOfOwnColor {} -> False
  Quantity.ChosenColorsItIs -> False
  Quantity.ChosenSubtypes -> False
  Quantity.ChosenNumber _ -> False
  Quantity.NotedNumber _ -> False
  Quantity.ManaSpent _ -> False
  Quantity.WasToken -> False
  Quantity.WasAttacking _ -> False
  Quantity.WasBlocking _ -> False
  Quantity.WasBlockedThisTurn -> False
  Quantity.Convokers -> False
  Quantity.ControlGained _ _ -> False
  Quantity.PlayedBy _ -> False
  Quantity.DamageDealtThisTurn damage -> Maybe.isJust (ObjectDamage.to damage)
  Quantity.OpponentsAttacked _ _ -> False
  Quantity.AttackersDeclaredThisTurn _ -> False
  Quantity.AttackersDeclaredThisCombat -> False
  Quantity.DeclaredDuring {} -> False
  Quantity.AttackersInTheirLastTurn _ _ -> True
  Quantity.Tallied _ _ -> True
  Quantity.LifeChanged _ -> True
  Quantity.PlayersDealtDamage _ -> True
  Quantity.DamageDealtToPlayersThisTurn _ -> True
  Quantity.SpellsCast _ -> True
  Quantity.TimesHappened _ -> False
  Quantity.ActivationsThisTurn _ -> True
  Quantity.RollTotalsThisTurn _ -> True
  Quantity.PermanentsDiedThisTurn -> False
  Quantity.DamagePreventedThisWay -> False
  Quantity.CardsExiledWithSource -> False
  Quantity.SpellsCastUsingThisTurn _ -> False
  Quantity.InstructedThisTurn _ -> False
  Quantity.PhasesBegunThisTurn _ -> False
  Quantity.SubgamesThisMatch -> False
  Quantity.Recorded _ _ -> False
  Quantity.CommanderColors _ -> False
  Quantity.CompletedDungeon {} -> False
  Quantity.DraftNotes {} -> False
  Quantity.EnteredThisTurn -> False
  Quantity.PlaneswalkedTo _ -> False
  Quantity.EnteredFrom _ -> False
  Quantity.WasCastFrom _ -> False
  Quantity.BlockersBeyond _ -> False
  Quantity.StationMeasure -> False
  Quantity.ControllerGranted _ -> False
  Quantity.AgainstSlot _ -> False
  Quantity.AgainstExiledPile _ -> False
  Quantity.AgainstLastCardExiledWith _ -> False
  -- A compound: the fence above.
  Quantity.AsCast _ -> False

-- CR 202.3: each generic symbol contributes its number, each colored or
-- colorless symbol one, and each hybrid symbol its largest half (CR 202.3f). A
-- land has no mana cost (CR 202.1b), so its mana value is 0 (CR 202.3a).
manaValueOf :: Face.Face Card.Card -> Integer
manaValueOf face = maybe 0 manaCostValue (Face.manaCost face)

-- manaValueOf's arithmetic on a bare cost, for the one reader that holds a mana
-- cost no face prints: CR 719.2's inset frame
-- (Parun.Engine.Projection.View.withPrototype).
manaCostValue :: ManaCost.ManaCost -> Integer
manaCostValue (ManaCost.MkManaCost symbols) = Foldable.sum (fmap symbolValue symbols)

symbolValue :: ManaSymbol.ManaSymbol -> Integer
symbolValue symbol = case symbol of
  ManaSymbol.Generic n -> toInteger n
  ManaSymbol.OfType _ -> 1
  -- CR 202.3f: the largest component. Both halves of a colour/colour hybrid are
  -- one mana, so the largest is one.
  ManaSymbol.Hybrid {} -> 1
  -- CR 202.3f again, but here the halves differ: {2/B}'s generic half is the
  -- larger, so the symbol is worth 2 rather than every other typed symbol's 1.
  ManaSymbol.MonocoloredHybrid _ -> 2
  -- CR 202.3g, a rule of its own rather than CR 202.3f's largest component: the
  -- other half is 2 LIFE, not 2 mana, so there is no larger component to take.
  -- Mutagenic Growth ({G/P}) is 1, not 2.
  ManaSymbol.Phyrexian _ -> 1
  -- CR 202.3g again: rule 202.3g says "each Phyrexian mana symbol", and CR
  -- 107.4f's hybrid Phyrexian symbols are Phyrexian mana symbols. One, the same
  -- as the arm above and for the same reason -- the symbol is one mana however
  -- it is paid.
  ManaSymbol.HybridPhyrexian _ -> 1
  -- CR 202.3's own sentence, with no subrule: CR 107.4h makes {S} payable with
  -- one mana from a snow source, so Icehide Golem's mana value is 1.
  ManaSymbol.Snow -> 1
  -- CR 202.3e's first half: off the stack a variable's contribution to mana value
  -- is 0. The second half needs the object's announcement:
  -- Parun.Engine.Projection.View.withAnnouncedX.
  ManaSymbol.Variable -> 0
  -- One generic mana of a total cost; never on a printed one.
  ManaSymbol.ConfinedX _ -> 1
  -- Only ever asked of a payment, and no number.
  ManaSymbol.Endless _ -> 0

-- CR 107.3: how many {X} a mana cost prints. A count, since each moves the mana
-- value by the announced X (CR 202.3e).
variablesOf :: ManaCost.ManaCost -> Integer
variablesOf = toInteger . Foldable.length . filter (== ManaSymbol.Variable) . ManaCost.unwrap

-- CR 700.5: one player's devotion to a colour or combination of colours.
--
-- ONE QUESTION PER SYMBOL, and that is the whole content of CR 700.5's second
-- sentence: a symbol counts once if it is ANY of the named colours, so a {B/G}
-- counts once toward devotion to black and green rather than twice. Summing two
-- single-colour readings would be the other answer, and it is the wrong one.
--
-- CR 202.1b names the permanents that have no mana cost at all -- a land, and a
-- token whose creating effect gave it none -- so each contributes nothing; the
-- same Nothing covers a permanent the injected view cannot describe.
--
-- CR 700.5a's "effects that modify devotion" are added ONCE per question,
-- however many colours it names: Altar of the Pantheon's ruling 2020-01-24.
devotionOf :: Count.ViewOf -> Set.Set Color.Color -> PlayerId.PlayerId -> GameState.GameState -> Integer
devotionOf viewOf colors pid gs =
  let controlled = filter (\view -> Filter.controller view == Just pid) (Maybe.mapMaybe viewOf (Set.toList (GameState.battlefield gs)))
      counts symbol = Foldable.any (\x -> Set.member x colors) (ManaSymbolText.symbolColors symbol)
      symbols = Foldable.concatMap (filter counts . foldMap ManaCost.unwrap . Filter.manaCost) controlled
   in toInteger (Foldable.length symbols) + toInteger (Foldable.sum (fmap Filter.devotionBonus controlled))

-- CR 700.8a / 700.8b: how many creatures that player controls can fill
-- distinct slots among CR 700.8's four creature types, each filling one slot at
-- most. That is a maximum bipartite matching, not a per-type sum: a changeling
-- fills one slot, not four. Hall's theorem settles it over the sixteen subsets
-- of the types: a subset can be filled exactly when each of its own subsets has
-- at least as many creatures with one of those types.
--
-- data/scenarios/cost/cr-700-8b-a-changeling-fills-one-party-slot-so-tazri-takes-3-off.json
-- is what proves the matching.
partySizeOf :: Count.ViewOf -> PlayerId.PlayerId -> GameState.GameState -> Integer
partySizeOf viewOf pid gs =
  let partyTypes = Set.fromList [Subtype.Cleric, Subtype.Rogue, Subtype.Warrior, Subtype.Wizard]
      slotsOf oid = case viewOf oid of
        Just view
          | Filter.controller view == Just pid,
            Set.member CardType.Creature (Filter.cardTypes view) ->
              Set.intersection partyTypes (Filter.subtypes view)
        _ -> Set.empty
      members = filter (not . Set.null) (fmap slotsOf (Set.toList (GameState.battlefield gs)))
      fillable types =
        Foldable.all
          (\subset -> Foldable.length (filter (not . Set.disjoint subset) members) >= Set.size subset)
          (Set.toList (Set.powerSet types))
   in toInteger (Foldable.foldr (max . Set.size) 0 (filter fillable (Set.toList (Set.powerSet partyTypes))))

-- CR 702.30a's clock for one object, live or remembered: Object.controlClock
-- while the permanent is on the battlefield, and CR 608.2h's
-- Parun.Types.LastKnown.controlClock once CR 400.7 has deleted the incarnation
-- that carried it. Empty for an id naming neither, which reads as "no window",
-- Parun.Types.ControlClock's own spelling of that.
--
-- The live read FIRST, Parun.Engine.Target.lastKnownAdmits' ordering turned round:
-- a permanent still on the battlefield has a clock that is still moving, and its
-- record would be a stale one from an earlier incarnation of the same id.

-- | CR 110.2 / 608.2i: did this player come to control this object this turn?
-- A GameEvent.ControlChanged to them, or an entry this turn under them, the
-- ruling's other way to come under control. An entrant's first controller is
-- the `before` of its first change (the entry mints none, Event.sampleControl),
-- else `current`, the controller it has or last had.
controlGainedThisTurn :: GameState.GameState -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe PlayerId.PlayerId -> Bool
controlGainedThisTurn gs pid oid current =
  Foldable.any ((== pid) . ControlChanged.after) (Game.controlChangesThisTurn oid gs) || Game.enteredUnderThisTurn oid current gs == Just pid

-- | CR 608.2i: how many times this player did what the tally names this turn,
-- or during the turns a discard or draw tally names (Game.turnLog and
-- Game.drawsDuring, read from the perspective's seat for "since your last
-- turn"). Discards fold Game.discardOf rather than the Moved event the same
-- discard files, a cycled card counting (CR 702.29a) where the way admits it
-- (Game.discardAdmits); the filter reads the card as that Moved event saw it
-- leave the hand (CR 608.2i), since Discarded.card is the incarnation that
-- arrived. Draws read the turn-scoped tally Event keeps per draw; acts
-- Game.actionsDoneThisTurn's fold, dilemmas and crimes Game.doneThisTurn's.
--
-- Land plays read CR 305.2a's own tally, GameState.landsPlayed, which only an
-- active player's turn clears (Engine.openTurn): for anyone else it holds their
-- last turn's plays, and CR 305.3 makes this turn's 0. The scenario
-- river-of-tears-adds-blue-on-an-opponents-turn-after-a-land-on-its-controllers
-- proves the gate.
-- Excluding an origin, they fold the log's GameEvent.LandPlayed instead, which
-- names the zone (CR 305.1).
tallied :: Count.ViewOf -> Filter.Context -> TurnTally.TurnTally -> PlayerId.PlayerId -> GameState.GameState -> Integer
tallied viewOf context tally pid gs =
  let windowOf which = Filter.windowPlayer which context {Filter.recipient = Just pid}
   in case tally of
        TurnTally.CardsDiscarded (DiscardTally.MkDiscardTally way f which) ->
          let events = fmap LoggedEvent.event (Foldable.toList (Game.turnLog which (windowOf which) gs))
              leftHand =
                Map.fromList
                  ( do
                      event@(GameEvent.Moved moved) <- events
                      pure (ZoneChange.object (Moved.change moved), event)
                  )
              admits discarded =
                Discarded.player discarded == pid
                  && Game.discardAdmits way discarded
                  && maybe False (\view -> Filter.matches context view f) (Map.lookup (Discarded.card discarded) leftHand >>= Count.snapshotView viewOf context gs (EventShape.MovedFrom Zone.Hand))
           in toInteger (Foldable.length (filter admits (Maybe.mapMaybe Game.discardOf events)))
        TurnTally.CardsDrawn which -> toInteger (Game.drawsDuring which (windowOf which) pid gs)
        TurnTally.ActionsDone acts -> toInteger (Game.actionsDoneThisTurn acts gs pid)
        TurnTally.DilemmasFaced -> toInteger (Game.doneThisTurn Game.dilemmaFacer gs pid)
        TurnTally.CrimesCommitted -> toInteger (Game.doneThisTurn Game.criminal gs pid)
        TurnTally.CountersLost kind -> toInteger (Foldable.sum (Maybe.mapMaybe (countersLostBy kind pid . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs))))
        TurnTally.LandsPlayed excluding
          | not (Turn.hasTurnRunning gs pid) -> 0
          | Set.null excluding -> toInteger (Map.findWithDefault 0 pid (GameState.landsPlayed gs))
          | otherwise -> toInteger (Foldable.length (filter (playedNotFrom excluding pid gs) (Maybe.mapMaybe (landPlayedOf . LoggedEvent.event) (Foldable.toList (Turn.eventsThisTurn gs)))))

-- CR 107.14 / 122.1: how many counters of this kind an event took from this
-- player, paid or not.
countersLostBy :: PlayerCounterKind.PlayerCounterKind -> PlayerId.PlayerId -> GameEvent.GameEvent -> Maybe Natural.Type.Natural
countersLostBy kind pid event = case event of
  GameEvent.PlayerCountersRemoved removed
    | PlayerCountersRemoved.player removed == pid && PlayerCountersRemoved.kind removed == kind -> Just (PlayerCountersRemoved.amount removed)
  _ -> Nothing

-- CR 305.1 / 400.3: was this play `pid`'s, from none of `excluding` as `pid`'s
-- own zone? A per-player zone is its card's owner's, so a land played from
-- another player's hand (Sen Triplets) was not played from "your hand".
playedNotFrom :: Set.Set Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> LandPlayed.LandPlayed -> Bool
playedNotFrom excluding pid gs played =
  let excluded = case LandPlayed.from played of
        CastOrigin.FromZone from -> Set.member from excluding && (Zone.shared from || Game.ownerWithLastKnown (LandPlayed.land played) gs == Just pid)
        -- CR 400.11: outside the game is no zone `excluding` can name.
        CastOrigin.OutsideTheGame -> False
   in LandPlayed.player played == pid && not excluded

landPlayedOf :: GameEvent.GameEvent -> Maybe LandPlayed.LandPlayed
landPlayedOf event = case event of
  GameEvent.LandPlayed played -> Just played
  _ -> Nothing

controlClockOf :: GameState.GameState -> ObjectId.ObjectId -> Map.Map PlayerId.PlayerId ControlClock.ControlClock
controlClockOf gs oid = Maybe.fromMaybe Map.empty (Game.liveOrLastKnown Object.controlClock LastKnown.controlClock oid gs)

-- | CR 706.8a: the greatest number of these stored results sharing one value.
-- Grouped by VALUE alone, since Centaur of Attention's "of the same value" asks
-- nothing of the kind of die; no stored result is 0.
greatestOfOneValue :: Map.Map StoredResult.StoredResult Natural.Type.Natural -> Natural.Type.Natural
greatestOfOneValue stored =
  Foldable.foldl' max 0 (Map.fromListWith (+) (fmap (Bifunctor.first StoredResult.value) (Map.toList stored)))

-- | CR 607.2a / 613.7d: of the cards in exile that an ability of the context's
-- source exiled, the last one `criterion` matches (Game.lastExiled) --
-- Duplicant's "the last creature card exiled with it".
--
-- The membership test is Quantity.AgainstExiledPile's, Game.linkedPile's
-- OwnAbilities: data/scenarios/duplicant-ignores-what-an-acquired-ability-exiled.json
-- proves it skips what an acquired ability exiled. Read as the context's
-- reader (Filter.reader), a REGRESSION FENCE: no ability in data/cards/ an
-- object can acquire reads "the last card exiled with it". Nothing when the
-- context names no source or nothing matches.
lastCardExiledWith :: Count.ViewOf -> Filter.Context -> GameState.GameState -> Filter.Type.Filter Keyword.Type.Keyword -> Maybe ObjectId.ObjectId
lastCardExiledWith viewOf context gs criterion = do
  src <- Filter.source context
  Game.lastExiled (filter (matchesCard viewOf context criterion) (Game.linkedPile Nothing (Filter.reader context) (Count.readerAcquisition context src gs) ExiledPile.OwnAbilities src gs)) gs

-- Does this linked card match the filter naming which of the pile count?
matchesCard :: Count.ViewOf -> Filter.Context -> Filter.Type.Filter Keyword.Type.Keyword -> ObjectId.ObjectId -> Bool
matchesCard viewOf context criterion = maybe False (\view -> Filter.matches context view criterion) . viewOf

-- CR 901.11b: is this event one of these players planeswalking to this card?
walkedTo :: [PlayerId.PlayerId] -> ObjectId.ObjectId -> GameEvent.GameEvent -> Bool
walkedTo pids oid event = case event of
  GameEvent.TurnedUpOffDeck turned ->
    TurnedUpOffDeck.deck turned == SideDeck.Planar
      && TurnedUpOffDeck.card turned == oid
      && Foldable.elem (TurnedUpOffDeck.player turned) pids
  _ -> False

-- | CR 123.6 / 123.6d: does the word on a name sticker pass the test, given
-- the source's chosen number?
passesNameStickerTest :: Maybe Natural.Type.Natural -> NameStickerTest.NameStickerTest -> Text.Text -> Bool
passesNameStickerTest chosen test word = case test of
  NameStickerTest.AnyNameSticker -> True
  NameStickerTest.WithLetterCount (LetterCount.MkLetterCount comparison n) ->
    Filter.compares comparison (toInteger (NameWords.letterTotal word)) (toInteger n)
  NameStickerTest.BeginningWithChosenLetter -> maybe False (\x -> NameWords.beginsWithLetterAt x word) chosen
