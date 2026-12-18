// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHDistrictStreamer.h"
#include "NoWayHome.h"
#include "NWHGameInstance.h"
#include "Engine/DataTable.h"
#include "GameFramework/Pawn.h"
#include "Kismet/GameplayStatics.h"
#include "WorldPartition/DataLayer/DataLayerManager.h"
#include "WorldPartition/DataLayer/DataLayerInstance.h"

ANWHDistrictStreamer::ANWHDistrictStreamer()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickInterval = 1.0f;
}

void ANWHDistrictStreamer::BeginPlay()
{
	Super::BeginPlay();
	BuildDefaultHarareDistrictRegistry();
}

void ANWHDistrictStreamer::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);

	if (const APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(this, 0))
	{
		const ENWHHarareDistrict Detected = ResolveDistrictAtLocation(PlayerPawn->GetActorLocation());
		if (Detected != ActiveDistrict)
		{
			ActivateDistrict(Detected);
		}
	}
}

void ANWHDistrictStreamer::BuildDefaultHarareDistrictRegistry()
{
	DistrictRegistry.Empty();

	if (DistrictDataTable)
	{
		TArray<FNWHDistrictRow*> Rows;
		DistrictDataTable->GetAllRows<FNWHDistrictRow>(TEXT("ANWHDistrictStreamer"), Rows);
		for (const FNWHDistrictRow* Row : Rows)
		{
			if (Row)
			{
				DistrictRegistry.Add(Row->DistrictId, *Row);
			}
		}
	}

	if (DistrictRegistry.Num() > 0)
	{
		return;
	}

	// Canonical 14 Harare districts (centimeters relative to Harare CBD / Africa Unity Square origin)
	struct FSeedDistrict
	{
		ENWHHarareDistrict Id;
		const TCHAR* Code;
		const TCHAR* Name;
		FVector CenterCm;
		const TCHAR* Layer;
	};

	const FSeedDistrict Seeds[] = {
		{ ENWHHarareDistrict::LOC_01_HarareCBD,                 TEXT("LOC-01"), TEXT("Harare CBD"),                             FVector(0.0f, 0.0f, 0.0f),              TEXT("DL_Harare_LOC01_CBD") },
		{ ENWHHarareDistrict::LOC_02_TheAvenues,                TEXT("LOC-02"), TEXT("The Avenues"),                            FVector(0.0f, -120000.0f, 0.0f),        TEXT("DL_Harare_LOC02_Avenues") },
		{ ENWHHarareDistrict::LOC_03_Mbare,                     TEXT("LOC-03"), TEXT("Mbare"),                                  FVector(-110000.0f, 240000.0f, 0.0f),   TEXT("DL_Harare_LOC03_Mbare") },
		{ ENWHHarareDistrict::LOC_04_GranitesideMsasa,          TEXT("LOC-04"), TEXT("Graniteside & Msasa"),                    FVector(360000.0f, 160000.0f, 0.0f),    TEXT("DL_Harare_LOC04_Graniteside") },
		{ ENWHHarareDistrict::LOC_05_SouthertonWorkington,      TEXT("LOC-05"), TEXT("Southerton & Workington"),                FVector(-260000.0f, 180000.0f, 0.0f),   TEXT("DL_Harare_LOC05_Southerton") },
		{ ENWHHarareDistrict::LOC_06_WarrenParkHighfield,       TEXT("LOC-06"), TEXT("Warren Park & Highfield"),                FVector(-460000.0f, 220000.0f, 0.0f),   TEXT("DL_Harare_LOC06_Highfield") },
		{ ENWHHarareDistrict::LOC_07_AvondaleWestgateBelvedere, TEXT("LOC-07"), TEXT("Avondale, Westgate & Belvedere"),         FVector(-240000.0f, -260000.0f, 0.0f),  TEXT("DL_Harare_LOC07_Avondale") },
		{ ENWHHarareDistrict::LOC_08_Highlands,                 TEXT("LOC-08"), TEXT("Highlands"),                              FVector(340000.0f, -220000.0f, 0.0f),   TEXT("DL_Harare_LOC08_Highlands") },
		{ ENWHHarareDistrict::LOC_09_Borrowdale,                TEXT("LOC-09"), TEXT("Borrowdale"),                             FVector(380000.0f, -640000.0f, 0.0f),   TEXT("DL_Harare_LOC09_Borrowdale") },
		{ ENWHHarareDistrict::LOC_10_MountPleasant,             TEXT("LOC-10"), TEXT("Mount Pleasant"),                         FVector(60000.0f, -480000.0f, 0.0f),    TEXT("DL_Harare_LOC10_MtPleasant") },
		{ ENWHHarareDistrict::LOC_11_SouthHighDensity,          TEXT("LOC-11"), TEXT("South High Density"),                     FVector(-320000.0f, 520000.0f, 0.0f),   TEXT("DL_Harare_LOC11_SouthHD") },
		{ ENWHHarareDistrict::LOC_12_AirportRdRGMIntl,          TEXT("LOC-12"), TEXT("Airport Rd & RGM Intl"),                  FVector(420000.0f, 680000.0f, 0.0f),    TEXT("DL_Harare_LOC12_Airport") },
		{ ENWHHarareDistrict::LOC_13_OuterGranite,              TEXT("LOC-13"), TEXT("Outer Granite"),                          FVector(780000.0f, 340000.0f, 0.0f),    TEXT("DL_Harare_LOC13_OuterGranite") },
		{ ENWHHarareDistrict::LOC_14_LakeChiveroDonnybrook,     TEXT("LOC-14"), TEXT("Lake Chivero, Donnybrook & Old Hararians"), FVector(-820000.0f, 640000.0f, 0.0f), TEXT("DL_Harare_LOC14_Chivero") }
	};

	for (const FSeedDistrict& S : Seeds)
	{
		FNWHDistrictRow Row;
		Row.DistrictId = S.Id;
		Row.LocationCode = FName(S.Code);
		Row.DisplayName = FText::FromString(S.Name);
		Row.WorldCenterCm = S.CenterCm;
		Row.DataLayerName = FName(S.Layer);
		Row.MaxActiveCrowdNPCs = 10;
		DistrictRegistry.Add(S.Id, Row);
	}
}

void ANWHDistrictStreamer::ActivateDistrict(ENWHHarareDistrict DistrictId)
{
	ActiveDistrict = DistrictId;

	if (const FNWHDistrictRow* Row = DistrictRegistry.Find(DistrictId))
	{
		if (UWorld* World = GetWorld())
		{
			if (UDataLayerManager* DataLayerMgr = UDataLayerManager::GetDataLayerManager(World))
			{
				if (const UDataLayerInstance* LayerInst = DataLayerMgr->GetDataLayerInstanceFromName(Row->DataLayerName))
				{
					DataLayerMgr->SetDataLayerInstanceRuntimeState(LayerInst, EDataLayerRuntimeState::Activated);
				}
			}
		}

		UE_LOG(LogNoWayHome, Log, TEXT("ANWHDistrictStreamer: Activated %s (%s)"),
			*Row->LocationCode.ToString(), *Row->DisplayName.ToString());
	}

	if (UNWHGameInstance* GI = GetGameInstance<UNWHGameInstance>())
	{
		GI->SetCurrentDistrict(DistrictId);
	}

	OnDistrictStreamed.Broadcast(DistrictId, true);
}

ENWHHarareDistrict ANWHDistrictStreamer::ResolveDistrictAtLocation(const FVector& WorldLocationCm) const
{
	ENWHHarareDistrict ClosestDistrict = ActiveDistrict;
	float BestDistSq = TNumericLimits<float>::Max();

	for (const TPair<ENWHHarareDistrict, FNWHDistrictRow>& Pair : DistrictRegistry)
	{
		const float DistSq = FVector::DistSquared2D(WorldLocationCm, Pair.Value.WorldCenterCm);
		if (DistSq < BestDistSq)
		{
			BestDistSq = DistSq;
			ClosestDistrict = Pair.Key;
		}
	}

	return ClosestDistrict;
}
