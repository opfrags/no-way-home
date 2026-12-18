// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#pragma once

#include "CoreMinimal.h"
#include "Engine/DataTable.h"
#include "NWHGameTypes.generated.h"

/**
 * Canonical 14 Harare, Zimbabwe districts (LOC-01 through LOC-14) for World Partition
 * streaming, crowd rotation, ZESA load-shedding zones, and mission routing.
 */
UENUM(BlueprintType)
enum class ENWHHarareDistrict : uint8
{
	LOC_01_HarareCBD                UMETA(DisplayName = "LOC-01: Harare CBD"),
	LOC_02_TheAvenues               UMETA(DisplayName = "LOC-02: The Avenues"),
	LOC_03_Mbare                    UMETA(DisplayName = "LOC-03: Mbare"),
	LOC_04_GranitesideMsasa         UMETA(DisplayName = "LOC-04: Graniteside & Msasa"),
	LOC_05_SouthertonWorkington     UMETA(DisplayName = "LOC-05: Southerton & Workington"),
	LOC_06_WarrenParkHighfield      UMETA(DisplayName = "LOC-06: Warren Park & Highfield"),
	LOC_07_AvondaleWestgateBelvedere UMETA(DisplayName = "LOC-07: Avondale, Westgate & Belvedere"),
	LOC_08_Highlands                UMETA(DisplayName = "LOC-08: Highlands"),
	LOC_09_Borrowdale               UMETA(DisplayName = "LOC-09: Borrowdale"),
	LOC_10_MountPleasant            UMETA(DisplayName = "LOC-10: Mount Pleasant"),
	LOC_11_SouthHighDensity         UMETA(DisplayName = "LOC-11: South High Density"),
	LOC_12_AirportRdRGMIntl         UMETA(DisplayName = "LOC-12: Airport Rd & RGM Intl"),
	LOC_13_OuterGranite             UMETA(DisplayName = "LOC-13: Outer Granite"),
	LOC_14_LakeChiveroDonnybrook    UMETA(DisplayName = "LOC-14: Lake Chivero, Donnybrook & Old Hararians")
};

/**
 * ZESA national power grid state across Harare districts.
 */
UENUM(BlueprintType)
enum class ENWHZesaGridState : uint8
{
	GridOnline      UMETA(DisplayName = "Grid Online (Full ZESA Power)"),
	Stage1Shedding  UMETA(DisplayName = "Stage 1 Load Shedding (Rolling Suburbs)"),
	Stage2Shedding  UMETA(DisplayName = "Stage 2 Load Shedding (CBD Inverters + Generators)"),
	Blackout        UMETA(DisplayName = "Full ZESA Blackout (Torch / Solar / Generator Only)")
};

/**
 * Harare Highveld seasonal weather states.
 */
UENUM(BlueprintType)
enum class ENWHHarareWeather : uint8
{
	ClearHighveldSun    UMETA(DisplayName = "Clear Highveld Sun"),
	JacarandaBreeze     UMETA(DisplayName = "Jacaranda Breeze (October Warm)"),
	AfternoonThunder    UMETA(DisplayName = "Highveld Afternoon Thunderstorm"),
	SummerDownpour      UMETA(DisplayName = "Summer Rainstorm"),
	CrispWinterEvening  UMETA(DisplayName = "Crisp Winter Evening")
};

/**
 * Five narrative ending branches driven by the 7-Pillar Trust matrix.
 */
UENUM(BlueprintType)
enum class ENWHEndingBranch : uint8
{
	Undetermined        UMETA(DisplayName = "Undetermined"),
	ReckoningPublic     UMETA(DisplayName = "The Public Reckoning (Whistleblower)"),
	SyndicateCrown      UMETA(DisplayName = "Crown of Gold (Cartel Takeover)"),
	ShadowExile         UMETA(DisplayName = "Shadow Exile (RGM Intl Escape)"),
	StreetSolidarity    UMETA(DisplayName = "Mbare & Avenues Solidarity"),
	ScorchedLedger      UMETA(DisplayName = "Scorched Ledger (Zero-Trust Burn)")
};

/**
 * Vehicle classes tailored for Harare Right-Hand-Drive traffic & player driving.
 */
UENUM(BlueprintType)
enum class ENWHVehicleArchetype : uint8
{
	HondaFitGE6         UMETA(DisplayName = "Honda Fit GE6 (Mushikashika)"),
	ToyotaHiAceKombi    UMETA(DisplayName = "Toyota HiAce Kombi"),
	BMWE30Gusheshe      UMETA(DisplayName = "BMW E30 325is (Gusheshe)"),
	ToyotaMarkX         UMETA(DisplayName = "Toyota Mark X"),
	ToyotaAltezza       UMETA(DisplayName = "Toyota Altezza"),
	GoldEscortSUV       UMETA(DisplayName = "Syndicate Escort 4x4")
};

/**
 * Playable protagonist selector (Tendai Moyo / Aria Ndlovu).
 */
UENUM(BlueprintType)
enum class ENWHPlayableCharacter : uint8
{
	TendaiMoyo  UMETA(DisplayName = "Tendai Moyo"),
	AriaNdlovu  UMETA(DisplayName = "Aria Ndlovu")
};

/**
 * 7-Pillar Trust matrix governing relationships, faction access, and the 5 endings.
 */
USTRUCT(BlueprintType)
struct NOWAYHOME_API FNWHSevenPillarTrust
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float FamilyTrust = 50.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float AriaBond = 50.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float MbareStreetRep = 35.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float GoldSyndicateStanding = 15.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float CivicPressCredibility = 40.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float PoliceHeat = 10.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Trust", meta = (ClampMin = "0.0", ClampMax = "100.0"))
	float HarareCommunityTrust = 50.0f;

	/** Evaluates the current dominant ending branch based on the 7 trust pillars. */
	ENWHEndingBranch EvaluateEndingBranch() const
	{
		if (CivicPressCredibility >= 75.0f && FamilyTrust >= 65.0f)
		{
			return ENWHEndingBranch::ReckoningPublic;
		}
		if (GoldSyndicateStanding >= 80.0f && HarareCommunityTrust < 45.0f)
		{
			return ENWHEndingBranch::SyndicateCrown;
		}
		if (MbareStreetRep >= 75.0f && HarareCommunityTrust >= 70.0f)
		{
			return ENWHEndingBranch::StreetSolidarity;
		}
		if (PoliceHeat >= 85.0f && AriaBond >= 60.0f)
		{
			return ENWHEndingBranch::ShadowExile;
		}
		if (FamilyTrust < 25.0f && CivicPressCredibility < 25.0f && GoldSyndicateStanding < 25.0f)
		{
			return ENWHEndingBranch::ScorchedLedger;
		}
		return ENWHEndingBranch::Undetermined;
	}
};

/**
 * DataTable row for all 160 unique Harare characters (10 Core + 10 Side-Quest + 140 District Rotating).
 */
USTRUCT(BlueprintType)
struct NOWAYHOME_API FNWHCharacterRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	FName CharacterId;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	FText DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	FString RoleTitle;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	bool bIsCoreStoryline = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	bool bIsFemale = false;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	ENWHHarareDistrict HomeDistrict = ENWHHarareDistrict::LOC_01_HarareCBD;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character")
	TSoftObjectPtr<USkeletalMesh> SkeletalMeshAsset;

	/** Primary V20 parametric body morph target name (e.g. 01_Athletic_Male .. 16_Broad_Strong_Female). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Morphs")
	FName PrimaryBodyMorphName = TEXT("01_Athletic_Male");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Morphs", meta = (ClampMin = "0.0", ClampMax = "1.0"))
	float PrimaryBodyMorphWeight = 1.0f;

	/** Optional secondary morph target name (conflict-free blend). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Morphs")
	FName SecondaryBodyMorphName = NAME_None;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Morphs", meta = (ClampMin = "0.0", ClampMax = "0.5"))
	float SecondaryBodyMorphWeight = 0.0f;

	/** One of the 8 verified 2K Zimbabwean skin PBR texture sets. */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Appearance")
	FName SkinPBRSetId = TEXT("skin_male_athletic_warm");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Appearance")
	FName HairstyleId = TEXT("low_skin_fade_boxed_beard");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Appearance")
	FName DefaultStreetAnimClip = TEXT("Idle_Street_Relaxed");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Character|Appearance")
	float TargetHeightCm = 178.0f;
};

/**
 * DataTable row for stride-locked real mocap animation assets.
 */
USTRUCT(BlueprintType)
struct NOWAYHOME_API FNWHAnimationRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	FName ClipId;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	TSoftObjectPtr<UAnimSequence> AnimSequence;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	float AuthorStrideSpeedCmPerSec = 145.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	float MinPlayRate = 0.65f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	float MaxPlayRate = 1.45f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	bool bLooping = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Animation")
	bool bUseRootMotion = false;
};

/**
 * DataTable row defining each of Harare's 14 districts for World Partition streaming & ZESA zoning.
 */
USTRUCT(BlueprintType)
struct NOWAYHOME_API FNWHDistrictRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	ENWHHarareDistrict DistrictId = ENWHHarareDistrict::LOC_01_HarareCBD;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	FName LocationCode = TEXT("LOC-01");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	FText DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	FVector WorldCenterCm = FVector::ZeroVector;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	float StreamRadiusCm = 75000.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	FName DataLayerName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	int32 MaxActiveCrowdNPCs = 10;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "District")
	int32 ZesaLoadSheddingGroup = 1;
};

/**
 * DataTable row for Harare Right-Hand-Drive Chaos Vehicle definitions.
 */
USTRUCT(BlueprintType)
struct NOWAYHOME_API FNWHVehicleRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	FName VehicleId;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	FText DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	ENWHVehicleArchetype Archetype = ENWHVehicleArchetype::HondaFitGE6;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	float MassKg = 1120.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	float MaxEngineTorqueNm = 145.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	float MaxSpeedKmh = 165.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	int32 PassengerCapacity = 4;

	/** True for Zimbabwe Right-Hand-Drive steering layout (driver enters from right-hand side). */
	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	bool bRightHandDrive = true;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Vehicle")
	FVector DriverDoorLocalOffsetCm = FVector(15.0f, 115.0f, 0.0f);
};

/**
 * DataTable row for Gold Mafia storyline & Harare side-quest missions.
 */
USTRUCT(BlueprintType)
struct NOWAYHOME_API FNWHMissionRow : public FTableRowBase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	FName MissionId;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	FText Title;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	FText ObjectiveSummary;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	int32 ActNumber = 1;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	ENWHHarareDistrict TargetDistrict = ENWHHarareDistrict::LOC_01_HarareCBD;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	FVector ObjectiveWorldLocationCm = FVector::ZeroVector;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	float CompletionRadiusCm = 450.0f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	FName NextMissionId = NAME_None;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	int32 RewardUsdCents = 0;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Mission")
	bool bTriggersZesaBlackout = false;
};
