{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerDrawsNthCardSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SourcePlayer as SourcePlayer
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerDrawsNthCard" $ do
  -- Underworld Dreams' shape read from the other side: WHICH draw of the turn
  -- fires the ability, not how many cards are drawn.
  Spec.it s "MkPlayerDrawsNthCard, both keys" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      ( PlayerDrawsNthCard.MkPlayerDrawsNthCard
          { PlayerDrawsNthCard.player = PlayerScope.Related PlayerRelation.You,
            PlayerDrawsNthCard.nth = Just 2,
            PlayerDrawsNthCard.within = Nothing,
            PlayerDrawsNthCard.exceptFirstInDrawStep = False,
            PlayerDrawsNthCard.playerWho = Nothing,
            PlayerDrawsNthCard.card = Nothing
          }
      )
      " {\"player\":{\"type\":\"You\"},\"nth\":2} "
  -- Teferi, Hero of Dominaria's emblem: every draw, so no key.
  Spec.it s "no ordinal writes no key" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.You) Nothing Nothing False Nothing Nothing)
      " {\"player\":{\"type\":\"You\"}} "
  -- Wiretapping: the first draw of each of your draw steps.
  Spec.it s "a step writes its StepBegins" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      ( PlayerDrawsNthCard.MkPlayerDrawsNthCard
          { PlayerDrawsNthCard.player = PlayerScope.Related PlayerRelation.You,
            PlayerDrawsNthCard.nth = Just 1,
            PlayerDrawsNthCard.within =
              Just
                ( StepBegins.MkStepBegins
                    { StepBegins.ordinal = Nothing,
                      StepBegins.phase = Phase.Beginning BeginningStep.DrawStep,
                      StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)
                    }
                ),
            PlayerDrawsNthCard.exceptFirstInDrawStep = False,
            PlayerDrawsNthCard.playerWho = Nothing,
            PlayerDrawsNthCard.card = Nothing
          }
      )
      " {\"player\":{\"type\":\"You\"},\"nth\":1,\"within\":{\"phase\":{\"type\":\"Beginning\",\"value\":\"DrawStep\"},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}} "
  -- Orcish Bowmasters: every draw but the drawer's own draw-step draw.
  Spec.it s "the draw-step exemption writes its flag" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.Opponent) Nothing Nothing True Nothing Nothing)
      " {\"player\":{\"type\":\"Opponent\"},\"exceptFirstInDrawStep\":true} "
  -- Psychic Possession: the player the Aura enchants (CR 303.4b).
  Spec.it s "a source-named drawer writes its scope" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.NamedBySource SourcePlayer.Enchanted) Nothing Nothing False Nothing Nothing)
      " {\"player\":{\"type\":\"NamedBySource\",\"value\":{\"type\":\"Enchanted\"}}} "
  -- Darigaaz's Whelp: "whenever you draw a Dragon card".
  Spec.it s "a described card writes its key" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.You) Nothing Nothing False Nothing (Just Filter.IsCard))
      " {\"player\":{\"type\":\"You\"},\"card\":{\"type\":\"IsCard\"}} "
  -- Wedding Ring's "an opponent who ... during their turn".
  Spec.it s "a playerWho writes its key" $
    CommonSpec.assertCodec
      s
      PlayerDrawsNthCard.codec
      (PlayerDrawsNthCard.MkPlayerDrawsNthCard (PlayerScope.Related PlayerRelation.Opponent) Nothing Nothing False (Just (Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer PlayerRef.Candidate) Comparison.AtLeast (Quantity.Literal 1)))) Nothing)
      " {\"player\":{\"type\":\"Opponent\"},\"playerWho\":{\"type\":\"Compares\",\"value\":{\"measured\":{\"type\":\"IsActivePlayer\",\"value\":{\"type\":\"Candidate\"}},\"comparison\":\"AtLeast\",\"threshold\":{\"type\":\"Literal\",\"value\":1}}}} "
