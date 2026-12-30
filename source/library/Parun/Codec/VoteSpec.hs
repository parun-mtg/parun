{-# LANGUAGE Safe #-}

module Parun.Codec.VoteSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Vote as Vote
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Vote as Vote
import qualified Parun.Types.VoteChoices as VoteChoices
import qualified Parun.Types.VoteObjects as VoteObjects
import qualified Parun.Types.VotePlayers as VotePlayers

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Vote" $ do
  -- CR 701.38a: the starter is the seat the vote begins with, and rule 701.38b's
  -- listed choices are the tagged half. Parun.Codec.VoteChoices,
  -- Parun.Codec.VoteObjects and Parun.Codec.VotePlayers have no spec of their
  -- own; these cases are it.
  Spec.it s "MkVote, Council's Judgment's object vote" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Objects
                VoteObjects.MkVoteObjects
                  { VoteObjects.filter = Filter.HasCardType CardType.Creature,
                    VoteObjects.slot = SlotName.MkSlotName (Text.pack "elected"),
                    VoteObjects.anyVotes = False,
                    VoteObjects.others = Nothing,
                    VoteObjects.graveyards = Nothing
                  },
            Vote.secret = False,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Objects\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"elected\"}}} "
  Spec.it s "MkVote, Vault 11: Voter's Dilemma's secret vote for up to one creature" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Objects
                VoteObjects.MkVoteObjects
                  { VoteObjects.filter = Filter.HasCardType CardType.Creature,
                    VoteObjects.slot = SlotName.MkSlotName (Text.pack "elected"),
                    VoteObjects.anyVotes = False,
                    VoteObjects.others = Nothing,
                    VoteObjects.graveyards = Nothing
                  },
            Vote.secret = True,
            Vote.upToOne = True
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Objects\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"elected\"}},\"secret\":true,\"upToOne\":true} "
  Spec.it s "MkVote, Trap the Trespassers' secret object vote binding every voted object" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Objects
                VoteObjects.MkVoteObjects
                  { VoteObjects.filter = Filter.HasCardType CardType.Creature,
                    VoteObjects.slot = SlotName.MkSlotName (Text.pack "elected"),
                    VoteObjects.anyVotes = True,
                    VoteObjects.others = Nothing,
                    VoteObjects.graveyards = Nothing
                  },
            Vote.secret = True,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Objects\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"elected\",\"anyVotes\":true}},\"secret\":true} "
  Spec.it s "MkVote, Crime Scene's secret object vote binding the others that got a vote" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Objects
                VoteObjects.MkVoteObjects
                  { VoteObjects.filter = Filter.HasCardType CardType.Creature,
                    VoteObjects.slot = SlotName.MkSlotName (Text.pack "elected"),
                    VoteObjects.anyVotes = False,
                    VoteObjects.others = Just (SlotName.MkSlotName (Text.pack "others")),
                    VoteObjects.graveyards = Nothing
                  },
            Vote.secret = True,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Objects\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"elected\",\"others\":\"others\"}},\"secret\":true} "
  Spec.it s "MkVote, Custodi Squire's vote for a card in your graveyard" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Objects
                VoteObjects.MkVoteObjects
                  { VoteObjects.filter = Filter.HasCardType CardType.Creature,
                    VoteObjects.slot = SlotName.MkSlotName (Text.pack "elected"),
                    VoteObjects.anyVotes = False,
                    VoteObjects.others = Nothing,
                    VoteObjects.graveyards = Just (PlayerScope.Related PlayerRelation.You)
                  },
            Vote.secret = False,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Objects\",\"value\":{\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"slot\":\"elected\",\"graveyards\":{\"type\":\"You\"}}}} "
  Spec.it s "MkVote, Plea for Power's word vote" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Words
                ( SlotName.MkSlotName (Text.pack "time")
                    :| [SlotName.MkSlotName (Text.pack "knowledge")]
                ),
            Vote.secret = False,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Words\",\"value\":[\"time\",\"knowledge\"]}} "
  -- Secret council (CR 207.2c): the one vote written with the key.
  Spec.it s "MkVote, Truth or Consequences' secret word vote" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices =
              VoteChoices.Words
                ( SlotName.MkSlotName (Text.pack "truth")
                    :| [SlotName.MkSlotName (Text.pack "consequences")]
                ),
            Vote.secret = True,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Words\",\"value\":[\"truth\",\"consequences\"]},\"secret\":true} "
  -- CR 701.38b's players, Mob Verdict's secret "another player" vote.
  Spec.it s "MkVote, Mob Verdict's secret player vote" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices = VoteChoices.Players VotePlayers.MkVotePlayers {VotePlayers.another = True, VotePlayers.slot = SlotName.MkSlotName (Text.pack "votes")},
            Vote.secret = True,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Players\",\"value\":{\"another\":true,\"slot\":\"votes\"}},\"secret\":true} "
  -- Círdan the Shipwright's "votes for a player", which may be oneself.
  Spec.it s "MkVote, a player vote open to every player" $
    CommonSpec.assertCodec
      s
      Vote.codec
      ( Vote.MkVote
          { Vote.starter = PlayerRef.Relative PlayerRelation.You,
            Vote.choices = VoteChoices.Players VotePlayers.MkVotePlayers {VotePlayers.another = False, VotePlayers.slot = SlotName.MkSlotName (Text.pack "votes")},
            Vote.secret = False,
            Vote.upToOne = False
          }
      )
      " {\"starter\":{\"type\":\"Relative\",\"value\":\"You\"},\"choices\":{\"type\":\"Players\",\"value\":{\"slot\":\"votes\"}}} "
