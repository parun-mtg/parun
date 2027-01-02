{-# LANGUAGE Safe #-}

module Parun.Codec.ReplacementEffectSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.ReplacementEffect as ReplacementEffect
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.AttachR as AttachR
import qualified Parun.Types.AttachRewrite as AttachRewrite
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterLossR as CounterLossR
import qualified Parun.Types.CounterPattern as CounterPattern
import qualified Parun.Types.CounterR as CounterR
import qualified Parun.Types.CounterSubject as CounterSubject
import qualified Parun.Types.CounteringR as CounteringR
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageR as DamageR
import qualified Parun.Types.DamageRewrite as DamageRewrite
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DieRollR as DieRollR
import qualified Parun.Types.DieRollRewrite as DieRollRewrite
import qualified Parun.Types.DrawCountR as DrawCountR
import qualified Parun.Types.DrawCountRewrite as DrawCountRewrite
import qualified Parun.Types.DrawR as DrawR
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Effect as Effect.Type
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.IgnoredRoll as IgnoredRoll
import qualified Parun.Types.InstructionR as InstructionR
import qualified Parun.Types.InstructionRewrite as InstructionRewrite
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeGainCause as LifeGainCause
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaProducer as ManaProducer
import qualified Parun.Types.ManaR as ManaR
import qualified Parun.Types.ManaScale as ManaScale
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PerformerR as PerformerR
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasePattern as PhasePattern
import qualified Parun.Types.PhaseR as PhaseR
import qualified Parun.Types.PhaseRewrite as PhaseRewrite
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlaneswalkR as PlaneswalkR
import qualified Parun.Types.PlaneswalkRewrite as PlaneswalkRewrite
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenR as TokenR
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TransformRewrite as TransformRewrite
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.TurnUpR as TurnUpR
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.UntapR as UntapR
import qualified Parun.Types.UntapRewrite as UntapRewrite
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let -- CR 615.5: the DamageR arm carries riders, so the codec takes the effect
      -- codec the card boundary would pass it.
      codec = ReplacementEffect.codec Card.codec (GrantedAbility.codec Card.codec) (Effect.codec Card.codec (GrantedAbility.codec Card.codec))
   in Spec.describe s "Parun.Codec.ReplacementEffect" $ do
        Spec.it s "ZoneChangeR (Rest in Peace, Anyones)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.ZoneChangeR
                ( ZoneChangeR.MkZoneChangeR
                    ZoneChangePattern.MkZoneChangePattern
                      { ZoneChangePattern.whenDestination = Just Zone.Graveyard,
                        ZoneChangePattern.whatObject = Filter.And [],
                        ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.AnyPlayer,
                        ZoneChangePattern.whenDiscarded = Nothing,
                        ZoneChangePattern.causedBy = Nothing,
                        ZoneChangePattern.duringResolution = False
                      }
                    Zone.Exile
                    False
                    False
                    LibraryPosition.defaultValue
                    False
                    Nothing
                    Seq.empty
                )
            )
            " {\"type\":\"ZoneChangeR\",\"value\":{\"matching\":{\"whenDestination\":\"Graveyard\"},\"destination\":\"Exile\"}} "
        -- The relation that distinguishes this from the shape above has to survive
        -- the wire too.
        Spec.it s "ZoneChangeR (Leyline of the Void, Opponents)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.ZoneChangeR
                ( ZoneChangeR.MkZoneChangeR
                    ZoneChangePattern.MkZoneChangePattern
                      { ZoneChangePattern.whenDestination = Just Zone.Graveyard,
                        ZoneChangePattern.whatObject = Filter.And [],
                        ZoneChangePattern.whoseObject = ControllerRelation.Related PlayerRelation.Opponent,
                        ZoneChangePattern.whenDiscarded = Nothing,
                        ZoneChangePattern.causedBy = Nothing,
                        ZoneChangePattern.duringResolution = False
                      }
                    Zone.Exile
                    False
                    False
                    LibraryPosition.defaultValue
                    False
                    Nothing
                    Seq.empty
                )
            )
            " {\"type\":\"ZoneChangeR\",\"value\":{\"matching\":{\"whenDestination\":\"Graveyard\",\"whoseObject\":{\"type\":\"Opponent\"}},\"destination\":\"Exile\"}} "
        -- CR 614.1c: EntryR's pattern is a bare Filter, and "as this permanent
        -- enters" is Filter.IsSource. AsCopy pins the exception-free rewrite beside it.
        Spec.it s "EntryR (Clone, IsSource + AsCopy)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) (Quantity.Literal 1) Nothing [] False Seq.empty (CopyDomain.InZone Zone.Battlefield) Nothing CopyRecipient.ThisObject True))))
            " {\"type\":\"EntryR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}}}} "
        -- CR 208.2b: Primal Plasma's ChoiceOf, carrying P/T and keywords.
        Spec.it s "EntryR (Primal Plasma, ChoiceOf)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.EntryR
                ( EntryR.MkEntryR
                    Filter.IsSource
                    ( EntryRewrite.ChoiceOf
                        [ EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 3 3), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty},
                          EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 1 6), EntryOption.keywords = Set.singleton Keyword.Defender, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}
                        ]
                    )
                )
            )
            " {\"type\":\"EntryR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"ChoiceOf\",\"value\":[{\"size\":{\"power\":3,\"toughness\":3}},{\"size\":{\"power\":1,\"toughness\":6},\"keywords\":[{\"type\":\"Defender\"}]}]}}} "
        -- CR 614.1d / 616.1b: the other-objects form, whose Filter is a real
        -- characteristic predicate rather than an identity test.
        Spec.it s "EntryR (Gather Specimens, an opponent's creature + UnderControlOf You)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.EntryR (EntryR.MkEntryR (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]) (EntryRewrite.UnderControlOf PlayerRelation.You)))
            " {\"type\":\"EntryR\",\"value\":{\"matching\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Creature\"},{\"type\":\"HeldBy\",\"value\":{\"holder\":\"Controller\",\"relation\":\"Opponent\"}}]},\"rewrite\":{\"type\":\"UnderControlOf\",\"value\":\"You\"}}} "
        -- Pattern and rewrite are both DATA, so both have to survive the trip.
        Spec.it s "DamageR (combat damage, prevented)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DamageR (DamageR.MkDamageR DamagePattern.MkDamagePattern {DamagePattern.whichKind = Just DamageKind.Combat, DamagePattern.whatSource = Filter.And [], DamagePattern.whatRecipient = Nothing, DamagePattern.whoRecipient = Nothing, DamagePattern.whichRecipient = Nothing, DamagePattern.whichSource = Nothing, DamagePattern.boundRecipient = Nothing, DamagePattern.whatAmount = Nothing} DamageRewrite.PreventAll Seq.empty False False))
            " {\"type\":\"DamageR\",\"value\":{\"matching\":{\"whichKind\":\"Combat\"},\"rewrite\":{\"type\":\"PreventAll\"}}} "
        -- CR 614.15 / 614.1a: source-scoped, any kind, and a flat instead-amount
        -- rather than a prevention.
        Spec.it s "DamageR (this source's damage, set to a flat amount)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DamageR (DamageR.MkDamageR DamagePattern.MkDamagePattern {DamagePattern.whichKind = Nothing, DamagePattern.whatSource = Filter.IsSource, DamagePattern.whatRecipient = Nothing, DamagePattern.whoRecipient = Nothing, DamagePattern.whichRecipient = Nothing, DamagePattern.whichSource = Nothing, DamagePattern.boundRecipient = Nothing, DamagePattern.whatAmount = Nothing} (DamageRewrite.Scale (Scaling.Exactly (Quantity.Literal 4))) Seq.empty False False))
            " {\"type\":\"DamageR\",\"value\":{\"matching\":{\"whatSource\":{\"type\":\"IsSource\"}},\"rewrite\":{\"type\":\"Scale\",\"value\":{\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":4}}}}} "
        Spec.it s "DamageR (any source's damage, doubled)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DamageR (DamageR.MkDamageR DamagePattern.MkDamagePattern {DamagePattern.whichKind = Nothing, DamagePattern.whatSource = Filter.And [], DamagePattern.whatRecipient = Nothing, DamagePattern.whoRecipient = Nothing, DamagePattern.whichRecipient = Nothing, DamagePattern.whichSource = Nothing, DamagePattern.boundRecipient = Nothing, DamagePattern.whatAmount = Nothing} (DamageRewrite.Scale (Scaling.Multiply 2)) Seq.empty False False))
            " {\"type\":\"DamageR\",\"value\":{\"matching\":{},\"rewrite\":{\"type\":\"Scale\",\"value\":{\"type\":\"Multiply\",\"value\":2}}}} "
        -- CR 614.8: regeneration, which names no subject of its own.
        Spec.it s "DestructionR (regenerate)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DestructionR (DestructionR.MkDestructionR Nothing (DestructionRewrite.Regenerate Seq.Empty)))
            " {\"type\":\"DestructionR\",\"value\":{\"rewrite\":{\"type\":\"Regenerate\"}}} "
        -- CR 122.1d -- engine-minted, so this is the only place its wire form is
        -- pinned whole. Bewitching Leechcraft's printed row is in
        -- Parun.Codec.UntapRSpec.
        Spec.it s "UntapR (a stun counter's replacement)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.UntapR (UntapR.MkUntapR Nothing Nothing UntapRewrite.RemoveStunCounter))
            " {\"type\":\"UntapR\",\"value\":{\"rewrite\":{\"type\":\"RemoveStunCounter\"}}} "
        -- CR 614.1a / 120.4c: Worship, the damage-scoped LifeLossR producer. The other
        -- shape -- an open cause and a scaled rewrite -- is Bloodletter of Aclazotz,
        -- whose halves round-trip in Parun.Codec.LifeLossPatternSpec and
        -- Parun.Codec.LifeLossRewriteSpec.
        Spec.it s "LifeLossR (Worship)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.LifeLossR
                ( LifeLossR.MkLifeLossR
                    LifeLossPattern.MkLifeLossPattern
                      { LifeLossPattern.whose = ControllerRelation.Related PlayerRelation.You,
                        LifeLossPattern.whichCause = Just LifeLossCause.ByDamage
                      }
                    (LifeLossRewrite.LeaveAtLeast 1)
                )
            )
            " {\"type\":\"LifeLossR\",\"value\":{\"matching\":{\"whose\":{\"type\":\"You\"},\"whichCause\":\"ByDamage\"},\"rewrite\":{\"type\":\"LeaveAtLeast\",\"value\":1}}} "
        -- CR 614.1a / 120.3c: Deification, the CounterLossR producer.
        Spec.it s "CounterLossR (Deification)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.CounterLossR (CounterLossR.MkCounterLossR (Filter.HasCardType CardType.Planeswalker) CounterKind.Loyalty 1))
            " {\"type\":\"CounterLossR\",\"value\":{\"onWhat\":{\"type\":\"HasCardType\",\"value\":\"Planeswalker\"},\"whichKind\":{\"type\":\"Loyalty\"},\"leaveAtLeast\":1}} "
        -- CR 614.1a / 119.10: Boon Reflection, the LifeGainR producer.
        Spec.it s "LifeGainR (Boon Reflection)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.LifeGainR
                ( LifeGainR.MkLifeGainR
                    (ControllerRelation.Related PlayerRelation.You)
                    LifeGainCause.AnyCause
                    (LifeGainRewrite.Scaled (Scaling.Multiply 2))
                )
            )
            " {\"type\":\"LifeGainR\",\"value\":{\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}}}} "
        -- CR 614.11 / 121.6: Words of Worship, the GainLife DrawR producer.
        Spec.it s "DrawR (Words of Worship)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DrawR (DrawR.MkDrawR (ControllerRelation.Related PlayerRelation.You) False False False Nothing Nothing (DrawRewrite.GainLife 5)))
            " {\"type\":\"DrawR\",\"value\":{\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"GainLife\",\"value\":5}}} "
        -- CR 121.2a: Alms Collector, the one DrawCountR producer.
        Spec.it s "DrawCountR (Alms Collector)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DrawCountR (DrawCountR.MkDrawCountR (ControllerRelation.Related PlayerRelation.Opponent) 2 DrawCountRewrite.EachDrawOne))
            " {\"type\":\"DrawCountR\",\"value\":{\"whose\":{\"type\":\"Opponent\"},\"atLeast\":2,\"rewrite\":\"EachDrawOne\"}} "
        -- CR 701.17a: Bruvac the Grandiloquent.
        Spec.it s "InstructionR (Bruvac the Grandiloquent)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.InstructionR (InstructionR.MkInstructionR PlayerInstruction.MillCards (ControllerRelation.Related PlayerRelation.Opponent) Nothing (InstructionRewrite.Scaled (Scaling.Multiply 2))))
            " {\"type\":\"InstructionR\",\"value\":{\"instruction\":\"MillCards\",\"whose\":{\"type\":\"Opponent\"},\"rewrite\":{\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}}}} "
        -- CR 706.6: Pixie Guide.
        Spec.it s "DieRollR (Pixie Guide)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.DieRollR (DieRollR.MkDieRollR (ControllerRelation.Related PlayerRelation.You) (DieRollRewrite.ExtraIgnoring IgnoredRoll.Lowest)))
            " {\"type\":\"DieRollR\",\"value\":{\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"ExtraIgnoring\",\"value\":\"Lowest\"}}} "
        -- The Unstable FAQ: Steamflogger Boss, its Filter trimmed to the subtype,
        -- with Leader, Super-Genius's instruction and rewrite.
        Spec.it s "PerformerR" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.PerformerR (PerformerR.MkPerformerR PlayerInstruction.Connive (Filter.HasSubtype (Subtype.Listed ListedSubtype.Rigger)) (InstructionRewrite.PerformFirst PlayerInstruction.DrawCards)))
            " {\"type\":\"PerformerR\",\"value\":{\"instruction\":\"Connive\",\"performer\":{\"type\":\"HasSubtype\",\"value\":\"Rigger\"},\"rewrite\":{\"type\":\"PerformFirst\",\"value\":\"DrawCards\"}}} "
        -- CR 106.12b: Naked Singularity's Plains.
        Spec.it s "ManaR (Naked Singularity)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.ManaR (ManaR.MkManaR (Filter.HasSubtype (Subtype.Listed ListedSubtype.Plains)) (Just (ManaInstead.OfType (ManaType.Colored Color.Red) ColorWording.Unwritten)) ManaScale.Keeps Nothing ManaProducer.TappedForMana PlayerRelation.AnyPlayer ManaFilter.Any False))
            " {\"type\":\"ManaR\",\"value\":{\"matching\":{\"type\":\"HasSubtype\",\"value\":\"Plains\"},\"produces\":{\"type\":\"OfType\",\"value\":{\"manaType\":{\"type\":\"Colored\",\"value\":\"Red\"}}}}} "
        -- CR 614.1a: Surprise, Nerd!, its Filter trimmed to the card type.
        Spec.it s "BonusR" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.BonusR (Filter.HasCardType CardType.Creature))
            " {\"type\":\"BonusR\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
        -- CR 701.6a / 614.1a: Guile, its effects left out.
        Spec.it s "CounteringR (Guile)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.CounteringR (CounteringR.MkCounteringR (ControllerRelation.Related PlayerRelation.You) Seq.empty))
            " {\"type\":\"CounteringR\",\"value\":{\"whose\":{\"type\":\"You\"},\"instead\":[]}} "
        -- CR 701.31 / 614.1a: Susan Foreman.
        Spec.it s "PlaneswalkR (Susan Foreman)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.PlaneswalkR (PlaneswalkR.MkPlaneswalkR (ControllerRelation.Related PlayerRelation.You) Nothing PlaneswalkRewrite.ArrangeTopTwo))
            " {\"type\":\"PlaneswalkR\",\"value\":{\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"ArrangeTopTwo\"}}} "
        -- CR 701.22a: Eligeth, Crossroads Augur.
        Spec.it s "InstructionR (Eligeth, Crossroads Augur)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.InstructionR (InstructionR.MkInstructionR PlayerInstruction.Scry (ControllerRelation.Related PlayerRelation.You) Nothing InstructionRewrite.DrawInstead))
            " {\"type\":\"InstructionR\",\"value\":{\"instruction\":\"Scry\",\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"DrawInstead\"}}} "
        -- A fixed kind, a real filter, and CR 614.16's AddMore.
        Spec.it s "CounterR (Hardened Scales)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.CounterR
                ( CounterR.MkCounterR
                    CounterPattern.MkCounterPattern
                      { CounterPattern.whichKind = Just CounterKind.PlusOnePlusOne,
                        CounterPattern.subject = CounterSubject.ByAnything,
                        CounterPattern.whose = ControllerRelation.Related PlayerRelation.You,
                        CounterPattern.onWhat = Filter.HasCardType CardType.Creature,
                        CounterPattern.onWho = Nothing,
                        CounterPattern.whichPlayerKind = Nothing
                      }
                    (Scaling.AddMore (Quantity.Literal 1))
                    False
                    False
                )
            )
            " {\"type\":\"CounterR\",\"value\":{\"matching\":{\"whichKind\":{\"type\":\"PlusOnePlusOne\"},\"subject\":{\"type\":\"ByAnything\"},\"whose\":{\"type\":\"You\"},\"onWhat\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"scaling\":{\"type\":\"AddMore\",\"value\":{\"type\":\"Literal\",\"value\":1}}}} "
        -- whichKind = Nothing means any kind, never "no kind", and the trivial filter
        -- matches every permanent. An absent whichKind key is what that Nothing
        -- means.
        Spec.it s "CounterR (Doubling Season, whichKind omitted)" $
          CommonSpec.assertCodec
            s
            codec
            ( ReplacementEffect.CounterR
                ( CounterR.MkCounterR
                    CounterPattern.MkCounterPattern
                      { CounterPattern.whichKind = Nothing,
                        CounterPattern.subject = CounterSubject.ByEffect Nothing,
                        CounterPattern.whose = ControllerRelation.Related PlayerRelation.You,
                        CounterPattern.onWhat = Filter.And [],
                        CounterPattern.onWho = Nothing,
                        CounterPattern.whichPlayerKind = Nothing
                      }
                    (Scaling.Multiply 2)
                    False
                    False
                )
            )
            " {\"type\":\"CounterR\",\"value\":{\"matching\":{\"subject\":{\"type\":\"ByEffect\"},\"whose\":{\"type\":\"You\"},\"onWhat\":{\"type\":\"And\",\"value\":[]}},\"scaling\":{\"type\":\"Multiply\",\"value\":2}}} "
        -- Pattern and scaling are both DATA, so both have to survive the trip.
        Spec.it s "TokenR (Doubling Season, tokens)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.TokenR (TokenR.MkTokenR TokenPattern.MkTokenPattern {TokenPattern.creator = ControllerRelation.Related PlayerRelation.AnyPlayer, TokenPattern.whose = ControllerRelation.Related PlayerRelation.You, TokenPattern.whatToken = Filter.And [], TokenPattern.effectsOnly = False, TokenPattern.firstEachTurn = False} (Just (Scaling.Multiply 2)) Nothing False False))
            " {\"type\":\"TokenR\",\"value\":{\"matching\":{\"whose\":{\"type\":\"You\"}},\"scaling\":{\"type\":\"Multiply\",\"value\":2}}} "
        -- CR 614.1b: the payload is the pattern's keys, and a plain skip's
        -- defaulted `rewrite` key is left off.
        Spec.it s "PhaseR (Eon Hub, symmetric skip)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.PhaseR (PhaseR.MkPhaseR PhasePattern.MkPhasePattern {PhasePattern.whichPhase = SkipWindow.PartOfTurn (PhaseSelector.Step (Phase.Beginning BeginningStep.Upkeep)), PhasePattern.whosePhase = ControllerRelation.Related PlayerRelation.AnyPlayer} PhaseRewrite.Skip))
            " {\"type\":\"PhaseR\",\"value\":{\"whichPhase\":{\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"Upkeep\"}}}} "
        -- The baked player-scoped whosePhase = Among, which only Resolve's
        -- SkipPhase arm produces and no card authors (#437). The codec has to
        -- carry it either way.
        Spec.it s "PhaseR (Fatigue, player-scoped skip)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.PhaseR (PhaseR.MkPhaseR PhasePattern.MkPhasePattern {PhasePattern.whichPhase = SkipWindow.PartOfTurn (PhaseSelector.Step (Phase.Beginning BeginningStep.DrawStep)), PhasePattern.whosePhase = ControllerRelation.Among (Set.singleton (PlayerId.MkPlayerId 1))} PhaseRewrite.Skip))
            " {\"type\":\"PhaseR\",\"value\":{\"whichPhase\":{\"type\":\"Step\",\"value\":{\"type\":\"Beginning\",\"value\":\"DrawStep\"}},\"whosePhase\":{\"type\":\"Among\",\"value\":[1]}}} "
        -- The whole-phase selector, once Resolve has baked the player its resolution
        -- named -- the shape a bare Phase cannot spell (CR 500.1).
        Spec.it s "PhaseR (Stonehorn Dignitary, whole-phase skip)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.PhaseR (PhaseR.MkPhaseR PhasePattern.MkPhasePattern {PhasePattern.whichPhase = SkipWindow.PartOfTurn PhaseSelector.CombatPhase, PhasePattern.whosePhase = ControllerRelation.Among (Set.singleton (PlayerId.MkPlayerId 1))} PhaseRewrite.Skip))
            " {\"type\":\"PhaseR\",\"value\":{\"whichPhase\":{\"type\":\"CombatPhase\"},\"whosePhase\":{\"type\":\"Among\",\"value\":[1]}}} "
        -- CR 614.10b: Time Vault's optional whole-turn skip and its action, the
        -- rewrite beside the pattern's keys.
        Spec.it s "PhaseR (Time Vault, optional skip with an action)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.PhaseR (PhaseR.MkPhaseR PhasePattern.MkPhasePattern {PhasePattern.whichPhase = SkipWindow.WholeTurn TurnKind.AnyTurn, PhasePattern.whosePhase = ControllerRelation.Related PlayerRelation.You} (PhaseRewrite.MaySkipFor (Seq.singleton (Effect.Type.Proliferate Nothing)))))
            " {\"type\":\"PhaseR\",\"value\":{\"whichPhase\":{\"type\":\"Turn\"},\"whosePhase\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"MaySkipFor\",\"value\":[{\"type\":\"Proliferate\"}]}}} "
        -- CR 614.1e / 702.37b: megamorph's "as this permanent is turned face up, put a
        -- +1/+1 counter on it". Minted by Parun.Engine.Keyword rather than written by a
        -- card, and it round-trips anyway -- every arm of this type does.
        Spec.it s "TurnUpR (megamorph, CR 702.37b)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.TurnUpR (TurnUpR.MkTurnUpR Filter.IsSource (Just TurnUpProcedure.Morph) Nothing (TurnUpRewrite.WithCounters (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 1)))))
            " {\"type\":\"TurnUpR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"requiring\":\"Morph\",\"rewrite\":{\"type\":\"WithCounters\",\"value\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]}}} "
        -- CR 701.3a: Dinosaur Headdress's "as this Equipment becomes attached".
        Spec.it s "AttachR (Dinosaur Headdress)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.AttachR (AttachR.MkAttachR Filter.IsSource (AttachRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) (Quantity.Literal 1) Nothing [] False Seq.empty (CopyDomain.InPile ExiledPile.CraftMaterials) Nothing CopyRecipient.ItsHost False))))
            " {\"type\":\"AttachR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"among\":{\"type\":\"InPile\",\"value\":{\"type\":\"CraftMaterials\"}},\"recipient\":\"ItsHost\",\"optional\":false}}}} "
        -- CR 701.27i: Sephiroth, One-Winged Angel's "as this creature transforms".
        Spec.it s "TransformR (Sephiroth, One-Winged Angel)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.TransformR (TransformR.MkTransformR Filter.IsSource (TransformRewrite.RunEffects (Seq.singleton (Effect.Type.Proliferate Nothing)))))
            " {\"type\":\"TransformR\",\"value\":{\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"RunEffects\",\"value\":[{\"type\":\"Proliferate\"}]}}} "
        -- CR 701.32b: Bow to My Command's "as you set this scheme in motion".
        Spec.it s "SetInMotionR (Bow to My Command)" $
          CommonSpec.assertCodec
            s
            codec
            (ReplacementEffect.SetInMotionR PlayerRelation.Opponent)
            " {\"type\":\"SetInMotionR\",\"value\":\"Opponent\"} "
