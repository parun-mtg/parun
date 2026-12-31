{-# LANGUAGE Safe #-}

module Parun.Codec.Anchor where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.GroupQuantifier as GroupQuantifier
import qualified Parun.Codec.Holder as Holder
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.AnchorPool as AnchorPool
import qualified Parun.Types.GroupQuantifier as GroupQuantifier.Type
import qualified Parun.Types.Holder as Holder.Type
import qualified Parun.Types.SelfInclusion as SelfInclusion
import qualified Parun.Types.SlotName as SlotName.Type
import qualified Parun.Types.Ties as Ties

-- | Parametric in the filter's codec, which Parun.Codec.Filter supplies.
codec :: (Typeable.Typeable nested, Eq nested) => Codec.Codec nested -> Codec.Codec (Anchor.Anchor nested)
codec filterCodec =
  let quantifiers = GroupQuantifier.values
      inclusions = [minBound .. maxBound] :: [SelfInclusion.SelfInclusion]
      pools = [AnchorPool.Permanents, AnchorPool.ExiledCards, AnchorPool.GraveyardCards, AnchorPool.LibraryTops, AnchorPool.LibraryCards, AnchorPool.SpellsCastThisTurn]
      anyObject quantifier pool inclusion = Arm.payload (groupTag quantifier inclusion (poolWord pool)) filterCodec (Anchor.AnyObject quantifier pool inclusion) (\x -> case x of Anchor.AnyObject q p i y | q == quantifier, p == pool, i == inclusion -> Just y; _ -> Nothing)
      anyBound quantifier inclusion = Arm.payload (groupTag quantifier inclusion "Bound") (boundGroup filterCodec) (\(name, y) -> Anchor.AnyObject quantifier (AnchorPool.BoundAt name) inclusion y) (\x -> case x of Anchor.AnyObject q (AnchorPool.BoundAt name) i y | q == quantifier, i == inclusion -> Just (name, y); _ -> Nothing)
   in Arm.tagged
        tagOf
        ( [ Arm.payload "Bound" bound (uncurry Anchor.Bound) (\x -> case x of Anchor.Bound h y -> Just (h, y); _ -> Nothing),
            Arm.nullary "Evaluated" Anchor.Evaluated,
            Arm.nullary "Source" Anchor.Source
          ]
            <> (anyObject <$> quantifiers <*> pools <*> inclusions)
            <> (anyBound <$> quantifiers <*> inclusions)
            <> [ Arm.nullary "YourCommander" Anchor.YourCommander,
                 Arm.nullary "Host" Anchor.Host,
                 Arm.payload "Spliced" SlotName.codec Anchor.Spliced (\x -> case x of Anchor.Spliced y -> Just y; _ -> Nothing),
                 Arm.nullary "SpentMana" Anchor.SpentMana
               ]
        )

-- | A group anchor's tag: "AnyPermanent", "AnyOtherPermanent", "EachBound", "UniquelyMostCommonPermanent".
groupTag :: GroupQuantifier.Type.GroupQuantifier -> SelfInclusion.SelfInclusion -> String -> String
groupTag quantifier inclusion pool =
  let quantified = case quantifier of
        GroupQuantifier.Type.AnyMember -> "Any"
        GroupQuantifier.Type.EachMember -> "Each"
        GroupQuantifier.Type.MostCommon Ties.TiesIncluded -> "MostCommon"
        GroupQuantifier.Type.MostCommon Ties.TiesExcluded -> "UniquelyMostCommon"
        GroupQuantifier.Type.CommonToEach -> "CommonToEach"
        GroupQuantifier.Type.LatestMember -> "Latest"
      included = case inclusion of
        SelfInclusion.IncludesCandidate -> ""
        SelfInclusion.ExcludesCandidate -> "Other"
   in quantified <> included <> pool

-- | The word a pool contributes to its group tag.
poolWord :: AnchorPool.AnchorPool -> String
poolWord pool = case pool of
  AnchorPool.Permanents -> "Permanent"
  AnchorPool.ExiledCards -> "ExiledCard"
  AnchorPool.GraveyardCards -> "GraveyardCard"
  AnchorPool.LibraryTops -> "LibraryTop"
  AnchorPool.LibraryCards -> "LibraryCard"
  AnchorPool.SpellsCastThisTurn -> "SpellCastThisTurn"
  AnchorPool.BoundAt _ -> "Bound"

-- | The slot whose objects the group ranges over, and the filter admitting them.
boundGroup :: (Typeable.Typeable nested) => Codec.Codec nested -> Codec.Codec (SlotName.Type.SlotName, nested)
boundGroup filterCodec =
  Fields.object $
    (,)
      <$> Fields.required "slot" SlotName.codec fst
      <*> Fields.required "filter" filterCodec snd

-- | The slot, and the holder its members are narrowed by, absent for the whole group.
bound :: Codec.Codec (Maybe Holder.Type.Holder, SlotName.Type.SlotName)
bound =
  Fields.object $
    (,)
      <$> Fields.defaulted "heldAlike" Nothing (Common.maybe Holder.codec) fst
      <*> Fields.required "slot" SlotName.codec snd

tagOf :: Anchor.Anchor nested -> String
tagOf x = case x of
  Anchor.Bound {} -> "Bound"
  Anchor.Evaluated {} -> "Evaluated"
  Anchor.Source {} -> "Source"
  Anchor.AnyObject quantifier pool inclusion _ -> groupTag quantifier inclusion (poolWord pool)
  Anchor.YourCommander {} -> "YourCommander"
  Anchor.Host {} -> "Host"
  Anchor.Spliced {} -> "Spliced"
  Anchor.SpentMana {} -> "SpentMana"
