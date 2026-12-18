// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHPlayerCharacter.h"
#include "NoWayHome.h"
#include "NWHVehiclePawn.h"
#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/SpotLightComponent.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/SpringArmComponent.h"
#include "MotionWarpingComponent.h"

ANWHPlayerCharacter::ANWHPlayerCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	GetCapsuleComponent()->InitCapsuleSize(34.0f, 89.0f);

	bUseControllerRotationPitch = false;
	bUseControllerRotationYaw = false;
	bUseControllerRotationRoll = false;

	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	MoveComp->bOrientRotationToMovement = true;
	MoveComp->RotationRate = FRotator(0.0f, 540.0f, 0.0f);
	MoveComp->MaxWalkSpeed = JogSpeedCmPerSec;
	MoveComp->MaxWalkSpeedCrouched = CrouchSpeedCmPerSec;
	MoveComp->NavAgentProps.bCanCrouch = true;
	MoveComp->JumpZVelocity = 420.0f;
	MoveComp->AirControl = 0.25f;

	CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
	CameraBoom->SetupAttachment(RootComponent);
	CameraBoom->TargetArmLength = 290.0f;
	CameraBoom->SocketOffset = FVector(0.0f, 45.0f, 55.0f);
	CameraBoom->bUsePawnControlRotation = true;
	CameraBoom->bEnableCameraLag = true;
	CameraBoom->CameraLagSpeed = 12.0f;

	FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
	FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
	FollowCamera->bUsePawnControlRotation = false;

	ZesaTorchLight = CreateDefaultSubobject<USpotLightComponent>(TEXT("ZesaTorchLight"));
	ZesaTorchLight->SetupAttachment(GetMesh());
	ZesaTorchLight->SetRelativeLocation(FVector(20.0f, 10.0f, 135.0f));
	ZesaTorchLight->Intensity = 4500.0f;
	ZesaTorchLight->AttenuationRadius = 1800.0f;
	ZesaTorchLight->OuterConeAngle = 32.0f;
	ZesaTorchLight->SetLightColor(FLinearColor(1.0f, 0.94f, 0.82f));
	ZesaTorchLight->SetVisibility(false);

	MotionWarpingComp = CreateDefaultSubobject<UMotionWarpingComponent>(TEXT("MotionWarpingComp"));
}

void ANWHPlayerCharacter::BeginPlay()
{
	Super::BeginPlay();

	if (const APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (UEnhancedInputLocalPlayerSubsystem* InputSubsystem = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
		{
			if (HarareDefaultMappingContext)
			{
				InputSubsystem->AddMappingContext(HarareDefaultMappingContext, 0);
			}
		}
	}
}

void ANWHPlayerCharacter::Tick(float DeltaTime)
{
	Super::Tick(DeltaTime);
	UpdateStaminaAndSpeed(DeltaTime);
}

void ANWHPlayerCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);

	if (UEnhancedInputComponent* EIC = Cast<UEnhancedInputComponent>(PlayerInputComponent))
	{
		if (MoveAction)
		{
			EIC->BindAction(MoveAction, ETriggerEvent::Triggered, this, &ANWHPlayerCharacter::HandleMoveInput);
		}
		if (LookAction)
		{
			EIC->BindAction(LookAction, ETriggerEvent::Triggered, this, &ANWHPlayerCharacter::HandleLookInput);
		}
		if (SprintAction)
		{
			EIC->BindAction(SprintAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::StartSprint);
			EIC->BindAction(SprintAction, ETriggerEvent::Completed, this, &ANWHPlayerCharacter::StopSprint);
		}
		if (CrouchAction)
		{
			EIC->BindAction(CrouchAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::ToggleCrouchStealth);
		}
		if (VaultJumpAction)
		{
			EIC->BindAction(VaultJumpAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::TryDurawallVault);
		}
		if (CQCStrikeAction)
		{
			EIC->BindAction(CQCStrikeAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::PerformCQCStrike);
		}
		if (SmartphoneAction)
		{
			EIC->BindAction(SmartphoneAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::ToggleZimTokSmartphone);
		}
		if (ZesaTorchAction)
		{
			EIC->BindAction(ZesaTorchAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::ToggleZesaTorch);
		}
		if (VehicleInteractAction)
		{
			EIC->BindAction(VehicleInteractAction, ETriggerEvent::Started, this, &ANWHPlayerCharacter::TryEnterOrExitNearbyVehicle);
		}
	}
}

void ANWHPlayerCharacter::HandleMoveInput(const FInputActionValue& Value)
{
	if (!Controller || bIsVaulting)
	{
		return;
	}

	const FVector2D MovementVector = Value.Get<FVector2D>();
	const FRotator ControlRot = Controller->GetControlRotation();
	const FRotator YawRot(0.0f, ControlRot.Yaw, 0.0f);

	const FVector ForwardDir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::X);
	const FVector RightDir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::Y);

	AddMovementInput(ForwardDir, MovementVector.Y);
	AddMovementInput(RightDir, MovementVector.X);
}

void ANWHPlayerCharacter::HandleLookInput(const FInputActionValue& Value)
{
	if (!Controller)
	{
		return;
	}

	const FVector2D LookAxis = Value.Get<FVector2D>();
	AddControllerYawInput(LookAxis.X);
	AddControllerPitchInput(LookAxis.Y);
}

void ANWHPlayerCharacter::StartSprint()
{
	if (bSmartphoneActive || CurrentStamina < 10.0f)
	{
		return;
	}
	if (bIsCrouched)
	{
		UnCrouch();
	}
	bIsSprinting = true;
}

void ANWHPlayerCharacter::StopSprint()
{
	bIsSprinting = false;
}

void ANWHPlayerCharacter::ToggleCrouchStealth()
{
	if (bIsCrouched)
	{
		UnCrouch();
	}
	else
	{
		bIsSprinting = false;
		Crouch();
	}
}

bool ANWHPlayerCharacter::TryDurawallVault()
{
	if (bIsVaulting || !GetWorld())
	{
		return false;
	}

	const FVector Start = GetActorLocation() + FVector(0.0f, 0.0f, 45.0f);
	const FVector End = Start + GetActorForwardVector() * DurawallVaultReachCm;

	FHitResult WallHit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(DurawallVaultTrace), false, this);
	const bool bHitWall = GetWorld()->LineTraceSingleByChannel(WallHit, Start, End, ECC_Visibility, Params);

	if (bHitWall)
	{
		const FVector TopCheckStart = WallHit.ImpactPoint + GetActorForwardVector() * 35.0f + FVector(0.0f, 0.0f, DurawallMaxHeightCm);
		const FVector TopCheckEnd = WallHit.ImpactPoint + GetActorForwardVector() * 35.0f - FVector(0.0f, 0.0f, 20.0f);
		FHitResult LedgeHit;
		if (GetWorld()->LineTraceSingleByChannel(LedgeHit, TopCheckStart, TopCheckEnd, ECC_Visibility, Params))
		{
			const float LedgeDeltaZ = LedgeHit.ImpactPoint.Z - GetActorLocation().Z;
			if (LedgeDeltaZ > 20.0f && LedgeDeltaZ <= DurawallMaxHeightCm)
			{
				bIsVaulting = true;
				if (MotionWarpingComp)
				{
					MotionWarpingComp->AddOrUpdateWarpTargetFromLocationAndRotation(
						TEXT("DurawallLedge"), LedgeHit.ImpactPoint, GetActorRotation());
				}
				const FVector VaultDestination = LedgeHit.ImpactPoint + GetActorForwardVector() * 75.0f + FVector(0.0f, 0.0f, 92.0f);
				SetActorLocation(VaultDestination, true);
				bIsVaulting = false;
				UE_LOG(LogNoWayHome, Log, TEXT("ANWHPlayerCharacter: Vaulted Harare durawall (height %.1f cm)"), LedgeDeltaZ);
				return true;
			}
		}
	}

	Jump();
	return false;
}

void ANWHPlayerCharacter::PerformCQCStrike()
{
	if (!GetWorld())
	{
		return;
	}

	const float Now = GetWorld()->GetTimeSeconds();
	if (Now - LastCQCStrikeTimeSec < CQCStrikeCooldownSec)
	{
		return;
	}

	LastCQCStrikeTimeSec = Now;
	CQCComboStep = (CQCComboStep % 3) + 1;

	const FVector Start = GetActorLocation() + FVector(0.0f, 0.0f, 40.0f);
	const FVector End = Start + GetActorForwardVector() * CQCStrikeRangeCm;
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(CQCStrike), false, this);
	if (GetWorld()->SweepSingleByChannel(Hit, Start, End, FQuat::Identity, ECC_Pawn, FCollisionShape::MakeSphere(32.0f), Params))
	{
		UE_LOG(LogNoWayHome, Log, TEXT("ANWHPlayerCharacter: CQC Strike Combo %d landed on %s"),
			CQCComboStep, Hit.GetActor() ? *Hit.GetActor()->GetName() : TEXT("Target"));
	}
}

void ANWHPlayerCharacter::ToggleZimTokSmartphone()
{
	bSmartphoneActive = !bSmartphoneActive;
	if (bSmartphoneActive)
	{
		bIsSprinting = false;
	}
	UE_LOG(LogNoWayHome, Log, TEXT("ANWHPlayerCharacter: ZimTok Smartphone Mode %s"), bSmartphoneActive ? TEXT("ON") : TEXT("OFF"));
}

void ANWHPlayerCharacter::ToggleZesaTorch()
{
	bZesaTorchOn = !bZesaTorchOn;
	if (ZesaTorchLight)
	{
		ZesaTorchLight->SetVisibility(bZesaTorchOn);
	}
}

bool ANWHPlayerCharacter::TryEnterOrExitNearbyVehicle()
{
	APlayerController* PC = Cast<APlayerController>(GetController());
	if (!PC || !GetWorld())
	{
		return false;
	}

	ANWHVehiclePawn* NearestVehicle = nullptr;
	float BestDistSq = FMath::Square(VehicleEnterRadiusCm);

	for (TActorIterator<ANWHVehiclePawn> It(GetWorld()); It; ++It)
	{
		ANWHVehiclePawn* Candidate = *It;
		if (!Candidate)
		{
			continue;
		}
		const float DistSq = FVector::DistSquared(GetActorLocation(), Candidate->GetDriverDoorWorldLocation());
		if (DistSq < BestDistSq)
		{
			BestDistSq = DistSq;
			NearestVehicle = Candidate;
		}
	}

	if (NearestVehicle && NearestVehicle->EnterVehicleAsDriver(this, PC))
	{
		ActiveVehicle = NearestVehicle;
		return true;
	}

	return false;
}

void ANWHPlayerCharacter::UpdateStaminaAndSpeed(float DeltaTime)
{
	UCharacterMovementComponent* MoveComp = GetCharacterMovement();
	if (!MoveComp)
	{
		return;
	}

	const bool bMoving = GetVelocity().SizeSquared2D() > 100.0f;
	if (bIsSprinting && bMoving && !bIsCrouched)
	{
		CurrentStamina = FMath::Max(0.0f, CurrentStamina - 22.0f * DeltaTime);
		if (CurrentStamina <= 0.5f)
		{
			bIsSprinting = false;
		}
	}
	else
	{
		CurrentStamina = FMath::Min(MaxStamina, CurrentStamina + 18.0f * DeltaTime);
	}

	if (bSmartphoneActive)
	{
		MoveComp->MaxWalkSpeed = WalkSpeedCmPerSec;
	}
	else if (bIsSprinting)
	{
		MoveComp->MaxWalkSpeed = SprintSpeedCmPerSec;
	}
	else
	{
		MoveComp->MaxWalkSpeed = JogSpeedCmPerSec;
	}
}
