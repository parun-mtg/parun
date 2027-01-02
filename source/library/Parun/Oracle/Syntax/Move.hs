{-# LANGUAGE Safe #-}

-- What moves an object to another zone (CR 400.7), and what names it after.
module Parun.Oracle.Syntax.Move where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Return as Return
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Count as Count.Type
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.MoveDuration as MoveDuration
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scope as Scope.Type
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Grammar = Grammar.Grammar Scope.Scope

-- | A move of the object to the zone, from anywhere or from the origin given.
moving :: Zone.Zone -> Maybe Zone.Zone -> LibraryPlacement.LibraryPlacement -> ObjectRef.ObjectRef -> Effect
moving zone origin placement ref =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ref,
        MoveToZone.zone = zone,
        MoveToZone.riders = EntryRiders.defaultValue,
        MoveToZone.slot = Nothing,
        MoveToZone.origin = origin,
        MoveToZone.placement = placement,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }

-- | What moves an object to another zone or destroys it (CR 400.7, CR 701.8).
move :: Grammar Effect
move =
  let destroy how =
        Grammar.embed
          (\r -> Effect.Destroy Destroy.MkDestroy {Destroy.ref = r, Destroy.regenerability = how, Destroy.slot = Nothing, Destroy.buried = Nothing, Destroy.permanents = Nothing})
          (\e -> case e of Effect.Destroy d -> Just (Destroy.ref d); _ -> Nothing)
      to zone origin placement =
        Grammar.embed
          (moving zone origin placement)
          (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing)
      put zone = to zone Nothing LibraryPlacement.defaultValue
      at position = to Zone.Library Nothing (LibraryPlacement.Stated position)
      sacrifice :: Sacrificer.Sacrificer -> Grammar ObjectRef.ObjectRef -> Grammar Effect
      sacrifice who =
        Grammar.embed
          (\r -> Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect r who Nothing Nothing))
          (\e -> case e of Effect.Sacrifice x -> Just (SacrificeEffect.ref x); _ -> Nothing)
      card = Grammar.choice (fmap (Reference.inSlot . Reference.targetCardFrom PlayerRelation.You Nothing "") [Oracle.Filter.Singular, Oracle.Filter.Plural])
      -- "Target creature card and target land card", moved as one.
      pair =
        Grammar.partial
          (\(a, b) -> Just (ObjectRef.AllOf (a :| [b])))
          (\r -> case r of ObjectRef.AllOf (a :| [b]) -> Just (a, b); _ -> Nothing)
          (Grammar.both (Grammar.after card " and ") card)
      between first g final = Grammar.before first (Grammar.after g final)
      unregenerated g = Grammar.choice . fmap (\word -> between "destroy " g (". " <> word <> " can't be regenerated"))
      named = Reference.inSlot (Reference.again Reference.source (Reference.pronoun "it"))
      -- The card the source became is taken to be in your graveyard; what another
      -- creature became is in its owner's.
      -- The card the source became as it died, which its name then means (CR
      -- 400.7).
      fallen = Grammar.admitting (\s _ -> Scope.departed s == Just Target.selfSlot) (Grammar.exactly Reference.self (ObjectRef.InSlot Target.becameSlot))
      -- An Aura another player owns went to their graveyard.
      interred = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = Target.becameSlot, EachCardFromAmong.filter = Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You), EachCardFromAmong.first = False}
      buried = Grammar.choice [Grammar.embed (const interred) (const (Just Target.becameSlot)) Reference.remains, Grammar.admitting (\s r -> not (Reference.widowed s) && (r == ObjectRef.InSlot Target.selfSlot || Foldable.elem Target.selfSlot (Scope.antecedent s))) named]
      -- "That player" after it, its owner.
      owned e s = case e of
        Effect.MoveToZone m | ObjectRef.InSlot slot <- MoveToZone.ref m -> s {Scope.whom = Just (PlayerRef.HolderOfBound Holder.Owner Hop.Itself slot)}
        _ -> s
      -- The card the source became once it has left (CR 400.7).
      gone s = Scope.departed s == Just Target.selfSlot
      became = Grammar.admitting (\s _ -> gone s) (Grammar.exactly Reference.self Target.becameSlot)
      -- An Aura leaves as its host does.
      itself = Grammar.admitting (\s _ -> Scope.permanent s && not (gone s) && not (Reference.widowed s) && not (Set.member (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) (Scope.kinds s) && Foldable.null (Scope.host s))) Reference.source
      one = Reference.inSlot (Grammar.choice [Reference.remains, became, Reference.again itself (Reference.pronoun "it"), Grammar.admitting (\s _ -> Maybe.isJust (Scope.departed s)) (Reference.pronoun "that card"), Reference.that, Reference.targetPermanent Oracle.Filter.Singular])
      picks = Grammar.choice [Picking.one, Picking.several]
      -- "That land" is the source's host no longer, but what it was (CR 608.2h).
      unhoused r s = if r == ObjectRef.EachMatching Filter.IsHostOfSource then s {Scope.housed = False} else s
      -- The card something became as it left, or the permanent a card has become.
      followed = Grammar.admitting (\s slot -> Foldable.elem slot Reference.arrivals && Maybe.isJust (Scope.departed s) || Scope.risen s == Just slot || Scope.arrived s == Just slot) (Grammar.choice [Reference.pronoun "it", Reference.pronoun "that card", Reference.that])
      mine r = case r of
        ObjectRef.ChosenPermanents c -> Foldable.elem (Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)) (Noun.conjuncts (ChosenPermanents.filter c))
        _ -> False
      held r = case r of
        ObjectRef.EachMatching f -> Foldable.elem (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) (Noun.conjuncts f)
        _ -> False
      -- "Return all creatures to their owners' hands except for Merfolk and
      -- Serpents".
      sparing =
        Grammar.partial
          (\(fs, f) -> Just (ObjectRef.EachMatching (Noun.conjunction (fs <> [f]))))
          (\r -> case r of ObjectRef.EachMatching f | Just (fs, final) <- List.unsnoc (Noun.conjuncts f), Noun.isExcepted final -> Just (fs, final); _ -> Nothing)
          (Grammar.both (Grammar.before "return all " (Grammar.after (Noun.phrase Noun.Permanent Oracle.Filter.Plural) " to their owners' hands")) Noun.excepting)
      those = Grammar.choice [Reference.pronouns "them", Reference.pronouns "those creatures", Reference.thoseTokens]
      many = Grammar.choice [Reference.targetsJoined, Reference.namesakes, Reference.inSlot (Grammar.choice [Reference.targetPermanent Oracle.Filter.Plural, Reference.targetsAkin, those]), Reference.elected, Reference.every "all " Oracle.Filter.Plural]
   in Grammar.choice
        [ destroy Regenerability.Regenerable (Reference.noting unhoused (Grammar.before "destroy " Reference.objects)),
          destroy Regenerability.CantBeRegenerated (unregenerated Reference.object ["it", "that creature"]),
          destroy Regenerability.CantBeRegenerated (unregenerated (Grammar.choice [Reference.every "all " Oracle.Filter.Plural, Reference.every "each " Oracle.Filter.Singular]) ["they", "those creatures"]),
          Reference.preferring (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly ("exile " <> Reference.self) Effect.ExileThisSpell)) (put Zone.Exile (Grammar.before "exile " (Reference.preferring fallen Reference.objects))),
          Grammar.embed detaining (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.admitting (\s _ -> Scope.permanent s) (between "exile " Reference.objects (" until " <> Reference.self <> " leaves the battlefield"))),
          returning,
          Reference.noting owned (put Zone.Hand (between "return " (Grammar.choice [one, Reference.jointly, Reference.hosting]) " to its owner's hand")),
          put Zone.Hand (between "return " (Grammar.embed (\r -> ObjectRef.AllOf (r :| [ObjectRef.InSlot Target.selfSlot])) (\r -> case r of ObjectRef.AllOf (a :| _) -> Just a; _ -> Nothing) (Grammar.after (Grammar.choice [one, Reference.hosting]) (" and " <> Reference.self))) " to their owners' hands"),
          -- A spell returns itself from the stack.
          put Zone.Hand (between "return " (Grammar.admitting (\s _ -> not (Scope.permanent s)) (Grammar.exactly Reference.self (ObjectRef.EachSpell Filter.IsSource))) " to its owner's hand"),
          Reference.forgetting (put Zone.Exile (Grammar.before "exile " picks)),
          put Zone.Exile (Grammar.before "exile " (Reference.inSlot (Grammar.choice (fmap Reference.targetStrewn [Oracle.Filter.Singular, Oracle.Filter.Plural])))),
          put Zone.Exile (Grammar.before "exile " (Reference.inSlot Reference.targetSpell)),
          -- A card exiled goes to its owner's graveyard (CR 400.3), whoever puts it
          -- there.
          Reference.forgetting . Grammar.choice $
            [ put Zone.Graveyard (between "put " (Reference.inSlot (Reference.banished False ["it", "that card"])) " into its owner's graveyard"),
              Scope.rarely (put Zone.Graveyard (between "they put " (Reference.inSlot (Reference.banished False ["it", "that card"])) " into their graveyard"))
            ],
          Reference.forgetting (Grammar.embed detaining (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m); _ -> Nothing) (Grammar.admitting (\s _ -> Scope.permanent s) (between "exile " picks (" until " <> Reference.self <> " leaves the battlefield")))),
          Reference.forgetting (put Zone.Hand (between "return " Picking.one " to its owner's hand")),
          Reference.forgetting (put Zone.Hand (between "return " Picking.several " to their owner's hand")),
          -- The card a permanent became as it left.
          Scope.rarely (put Zone.Exile (between "exile " (Reference.inSlot (Grammar.admitting (\s slot -> slot == Target.becameSlot && Maybe.isJust (Scope.departed s)) (Reference.pronoun "that card"))) "")),
          -- A card just discarded.
          to Zone.Exile (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "exile " (Reference.inSlot (Grammar.admitting (\s _ -> Scope.befallen s == [Target.becameSlot] && Scope.called s == [Text.pack "card"]) Reference.that)) " from your graveyard"),
          -- "Whenever a creature card is put into your graveyard from your library, put
          -- it onto the battlefield."
          to Zone.Battlefield (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "put " (Reference.inSlot (Grammar.admitting (\s slot -> slot == Target.becameSlot && Scope.befallen s == [Target.becameSlot] && Scope.called s == [Text.pack "card"]) (Reference.pronoun "it"))) " onto the battlefield"),
          -- The cards just discarded.
          to Zone.Hand (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "return " (Reference.inSlot (Grammar.admitting (\s _ -> Scope.befallen s == [Target.becameSlot] && Scope.called s == [Text.pack "card"]) (Reference.pronouns "those cards"))) " from your graveyard to your hand"),
          -- The card just discarded, or the one sacrificed became.
          to Zone.Battlefield (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "put " (Reference.inSlot (Grammar.admitting (\_ slot -> slot == Target.becameSlot) Reference.asWorded)) " from a graveyard onto the battlefield under your control"),
          Reference.noting owned (put Zone.Hand (between "return " (Reference.inSlot (Grammar.choice [Reference.targetSpellOrPermanent, Reference.targetSpell])) " to its owner's hand")),
          put Zone.Hand (between "return " many " to their owners' hands"),
          to Zone.Command (Just Zone.Battlefield) LibraryPlacement.defaultValue (between "return " one " to the command zone"),
          put Zone.Hand (between "return " many " to their owner's hand"),
          put Zone.Hand (between "return " (Reference.every "each " Oracle.Filter.Singular) " to its owner's hand"),
          put Zone.Hand (between "return " (Reference.inSlot (Reference.targetCard PlayerRelation.Opponent Oracle.Filter.Singular)) " to their hand"),
          put Zone.Hand (between "return " pair " from your graveyard to your hand"),
          -- What is yours goes to your hand: the card the source or another object
          -- became, or a permanent you own.
          put Zone.Hand (between "return " (Reference.inSlot (Grammar.choice [became, Reference.remains, followed, Reference.owned Oracle.Filter.Singular, Reference.owned Oracle.Filter.Plural])) " to your hand"),
          Scope.rarely (put Zone.Hand (between "return " (Reference.inSlot (Grammar.choice [Reference.owned Oracle.Filter.Singular, Reference.owned Oracle.Filter.Plural])) " from the battlefield to your hand")),
          put Zone.Hand (between "return " (Reference.inSlot Reference.targetPermanentOrSuspended) " to its owner's hand"),
          put Zone.Hand (between "return " (Grammar.admitting (const mine) (Grammar.choice [Picking.one, Picking.several])) " to your hand"),
          put Zone.Hand (between "return " (Reference.inSlot (Reference.targetCard PlayerRelation.Opponent Oracle.Filter.Plural)) " to their hand"),
          Scope.rarely (put Zone.Hand (Grammar.before "return to their owners' hands " (Reference.every "all " Oracle.Filter.Plural))),
          put Zone.Hand sparing,
          Scope.rarely (put Zone.Hand (Grammar.before "return to its owner's hand " (Reference.every "each " Oracle.Filter.Singular))),
          to Zone.Battlefield (Just Zone.Command) LibraryPlacement.defaultValue (between "put " (Reference.inSlot Reference.source) " onto the battlefield from the command zone"),
          -- What another ability of the source exiled (CR 607.2a).
          Reference.forgetting . Grammar.choice $
            fmap
              (\(zone, cards, whose) -> put zone (between "return " (apiece cards) whose))
              [ (Zone.Hand, "the exiled card", " to its owner's hand"),
                (Zone.Hand, "the exiled cards", " to their owner's hand"),
                (Zone.Hand, "the exiled cards", " to their owners' hands"),
                (Zone.Graveyard, "the exiled card", " to its owner's graveyard"),
                (Zone.Graveyard, "the exiled cards", " to their owner's graveyard"),
                (Zone.Graveyard, "the exiled cards", " to their owners' graveyards")
              ],
          to Zone.Hand (Just Zone.Graveyard) LibraryPlacement.defaultValue (between "return " buried " from your graveyard to your hand"),
          -- CR 712.11a.
          Reference.forgetting $
            Grammar.embed
              (\(r, riders) -> case moving Zone.Battlefield (Just Zone.Graveyard) LibraryPlacement.defaultValue r of Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = riders}; e -> e)
              (\e -> case e of Effect.MoveToZone m -> Just (MoveToZone.ref m, MoveToZone.riders m); _ -> Nothing)
              (Grammar.both (between "return " buried " from your graveyard to the battlefield") (Grammar.admitting (const EntryRiders.transformed) (Return.riding False Oracle.Filter.Singular))),
          -- "Choose target artifact card in your graveyard. ... Return the chosen card".
          Scope.rarely (put Zone.Battlefield (between "return " (Reference.forgetting (Reference.inSlot (Reference.pronoun "the chosen card"))) " to the battlefield")),
          at LibraryPosition.Top (between "put " one " on top of its owner's library"),
          at LibraryPosition.Bottom (between "put " (Grammar.choice [one, Grammar.admitting (\s _ -> not (Scope.permanent s)) (Reference.inSlot Reference.source)]) " on the bottom of its owner's library"),
          -- CR 401.4.
          to Zone.Library Nothing (LibraryPlacement.EndChosenBy (Just Reference.you)) (between "put " one " on your choice of the top or bottom of its owner's library"),
          sacrifice Sacrificer.EffectController (Grammar.before "sacrifice " (Reference.inSlot (Grammar.choice [Reference.again Reference.source (Reference.pronoun "it"), Reference.that, those]))),
          sacrifice Sacrificer.EffectController (Grammar.before "sacrifice " Reference.designated),
          Reference.forgetting (sacrifice Sacrificer.PermanentController (Grammar.before "sacrifice " (Grammar.admitting (const held) (Reference.every "all " Oracle.Filter.Plural)))),
          sacrifice Sacrificer.PermanentController (Grammar.after (Reference.possessed Reference.hosting) " controller sacrifices it"),
          sacrifice Sacrificer.PermanentController (Reference.inSlot (Grammar.choice [Grammar.after (Reference.pronoun "its") " controller sacrifices it", Grammar.after (Reference.possessed Reference.that) " controller sacrifices it"]))
        ]

-- | An exile that ends as the source leaves the battlefield (CR 610.3).
detaining :: ObjectRef.ObjectRef -> Effect
detaining ref = case moving Zone.Exile Nothing LibraryPlacement.defaultValue ref of
  Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.duration = Just (MoveDuration.UntilLeavesTheBattlefield Nothing)}
  e -> e

-- | The cards the source's own abilities exiled, said as it leaves (CR 607.2a).
-- What the ability a token is created with says is of its creator's (CR 607.1d).
apiece :: String -> Grammar ObjectRef.ObjectRef
apiece literal =
  let linked pile = ObjectRef.EachCardInExiledPile EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = pile, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      left s = Scope.permanent s && Scope.departed s == Just Target.selfSlot
   in Grammar.choice
        [ Grammar.admitting (\s _ -> left s && not (Scope.quoted s)) (Grammar.exactly literal (linked ExiledPile.OwnAbilities)),
          Grammar.admitting (\s _ -> left s && Scope.quoted s && Set.member Filter.IsToken (Scope.kinds s)) (Grammar.exactly literal (linked ExiledPile.OfCreator))
        ]

-- | "Return that card to the battlefield under its owner's control": what was
-- exiled before it, what has died, or what another ability of the source exiled
-- (CR 607.2a).
returning :: Grammar Effect
returning =
  let make (ref, riders) = case moving Zone.Battlefield Nothing LibraryPlacement.defaultValue ref of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.riders = riders}
        e -> e
      match e = case e of
        Effect.MoveToZone m -> Just (MoveToZone.ref m, MoveToZone.riders m)
        _ -> Nothing
      returned number g = Grammar.choice [Grammar.both (Grammar.before "return " (Grammar.after g " to the battlefield")) (Return.riding False number), Scope.rarely (Grammar.both (Grammar.before "put " (Grammar.after g " onto the battlefield")) (Return.riding False number))]
      -- What left the battlefield is the card it became.
      gone = Grammar.admitting (\s slot -> Foldable.elem slot Reference.arrivals && Maybe.isJust (Scope.departed s)) (Grammar.choice [Reference.pronoun "it", carded])
      -- No card but what left is "that card", though its killer was named after it.
      carded = Reference.supposing (\s -> s {Scope.antecedent = filter (\slot -> Foldable.elem slot Reference.arrivals) (Scope.antecedent s)}) (Reference.pronoun "that card")
   in Reference.forgetting . Grammar.embed make match $
        Grammar.choice
          [ returned Oracle.Filter.Singular (Reference.inSlot (Reference.banished False ["it", "that card"])),
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (Reference.banished False ["her"]))),
            returned Oracle.Filter.Plural (Reference.inSlot (Reference.banished True ["them", "those cards"])),
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (Reference.banished True ["each of them"]))),
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (Reference.banished False ["the exiled card"]))),
            Scope.rarely (returned Oracle.Filter.Plural (Reference.inSlot (Reference.banished True ["the exiled cards"]))),
            -- The source by name, which it exiled.
            Scope.rarely (returned Oracle.Filter.Singular (Reference.inSlot (Grammar.admitting (\s _ -> Scope.antecedent s == [Target.selfSlot]) (Reference.banished False [Reference.self])))),
            -- What died is on the battlefield again, "that creature" being that one, and
            -- not the source's host, which an Aura returned after it names yet.
            Reference.noting (\(ref, _) s -> if ref == ObjectRef.InSlot Target.becameSlot then s {Scope.befallen = []} else s) (returned Oracle.Filter.Singular (Reference.inSlot gone)),
            -- The card the source became, by its name.
            returned Oracle.Filter.Singular (Reference.inSlot (Grammar.choice [Reference.remains, Grammar.admitting (\s _ -> Scope.departed s == Just Target.selfSlot) (Grammar.exactly Reference.self Target.becameSlot)])),
            returned Oracle.Filter.Singular (apiece "the exiled card"),
            returned Oracle.Filter.Plural (apiece "the exiled cards")
          ]

-- | A move whose object later words may name: a card exiled, which may return,
-- or one put onto the battlefield, which is then "it".
exiling :: Grammar Effect -> Grammar Effect
exiling g =
  let zoned zone e = case e of
        Effect.MoveToZone m | MoveToZone.zone m == zone -> Just m
        _ -> Nothing
      set slot e = case e of
        Effect.MoveToZone m -> Effect.MoveToZone m {MoveToZone.slot = slot}
        _ -> e
      numerous s = Scope.plural s || Maybe.isJust (Scope.gathered s)
      away slot e s = (many slot e s) {Scope.exiled = Just (slot, numerous s || emptied e)}
      -- "That many" after it, but where an event's own number is so called. Tokens
      -- exiled are no cards since (CR 111.7), nor is a melded permanent one.
      many slot e s =
        let whole = case fmap MoveToZone.ref (moved e) of
              Just (ObjectRef.EachMatching _) -> Quantity.Count Count.Type.MkCount {Count.Type.scope = Scope.Type.OverBound BoundReading.BeforeMove slot, Count.Type.filter = Filter.And [], Count.Type.aggregation = Aggregation.Members}
              _ -> Quantity.BoundCount slot
         in s {Scope.much = Monad.mplus (Scope.much s) (Just whole)}
      -- A whole hand.
      emptied e = case fmap MoveToZone.ref (moved e) of
        Just (ObjectRef.EachCardInHiddenZone _) -> True
        Just ObjectRef.EachCardInYourHand -> True
        _ -> False
      moved e = case e of
        Effect.MoveToZone m -> Just m
        _ -> Nothing
      back slot e s = (many slot e s) {Scope.antecedent = [slot], Scope.arrived = Just slot, Scope.called = [], Scope.gathered = Nothing, Scope.plural = maybe (Scope.plural s) snd (Scope.exiled s), Scope.exiled = Nothing}
      within zone name = Reference.fillingSuch (Maybe.isJust . zoned zone) name (zoned zone Monad.>=> MoveToZone.slot) set
      lost e after = case zoned Zone.Exile e of
        Just m | Maybe.isNothing (MoveToZone.slot m) -> after {Scope.adrift = Just (case MoveToZone.ref m of ObjectRef.InSlot slot -> slot; _ -> nameless)}
        _ -> after
      -- What no slot held.
      nameless = SlotName.MkSlotName Text.empty
      both = within Zone.Battlefield "returned" back (within Zone.Exile "exiled" away g)
   in both
        { Grammar.parse = \s t -> fmap (\(e, after, rest) -> (e, lost e after, rest)) (Grammar.parse both s t),
          Grammar.render = \s e -> fmap (fmap (lost e)) (Grammar.render both s e)
        }

-- | The slot of what was exiled for a later clause to ask after.
goneSlot :: SlotName.SlotName
goneSlot = SlotName.MkSlotName (Text.pack "exiled")

-- | An exile whose object a later clause asks after.
departing :: ObjectRef.ObjectRef -> [Effect]
departing r = case moving Zone.Exile Nothing LibraryPlacement.defaultValue r of
  Effect.MoveToZone m -> [Effect.MoveToZone m {MoveToZone.slot = Just goneSlot}]
  e -> [e]
