// Copyright (c) 2026 No Way Home — Harare, Zimbabwe. All Rights Reserved.

#include "NWHVehiclePawn.h"
#include "NoWayHome.h"
#include "NWHPlayerCharacter.h"
#include "Camera/CameraComponent.h"
#include "ChaosWheeledVehicleMovementComponent.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/SpringArmComponent.h"

ANWHVehiclePawn::ANWHVehiclePawn()
{
	VehicleSpringArm = CreateDefaultSubobject<USpringArmComponent>(TEXT("VehicleSpringArm"));
	VehicleSpringArm->SetupAttachment(RootComponent);
	VehicleSpringArm->TargetArmLength = 520.0f;
	VehicleSpringArm->SocketOffset = FVector(0.0f, 0.0f, 160.0f);
	VehicleSpringArm->bEnableCameraLag = true;
	VehicleSpringArm->CameraLagSpeed = 8.0f;
	VehicleSpringArm->bInheritPitch = false;
	VehicleSpringArm->bInheritRoll = false;

	VehicleCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("VehicleCamera"));
	VehicleCamera->SetupAttachment(VehicleSpringArm, USpringArmComponent::SocketName);

	// Default Harare RHD Honda Fit GE6 spec
	VehicleSpec.VehicleId = TEXT("VEH_HONDA_FIT_GE6");
	VehicleSpec.DisplayName = FText::FromString(TEXT("Honda Fit GE6 (Harare RHD)"));
	VehicleSpec.Archetype = ENWHVehicleArchetype::HondaFitGE6;
	VehicleSpec.bRightHandDrive = true;
	VehicleSpec.DriverDoorLocalOffsetCm = FVector(15.0f, 115.0f, 0.0f);
}

void ANWHVehiclePawn::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);

	if (UEnhancedInputComponent* EIC = Cast<UEnhancedInputComponent>(PlayerInputComponent))
	{
		if (ThrottleAction)
		{
			EIC->BindAction(ThrottleAction, ETriggerEvent::Triggered, this, &ANWHVehiclePawn::HandleThrottleInput);
			EIC->BindAction(ThrottleAction, ETriggerEvent::Completed, this, &ANWHVehiclePawn::HandleThrottleInput);
		}
		if (BrakeAction)
		{
			EIC->BindAction(BrakeAction, ETriggerEvent::Triggered, this, &ANWHVehiclePawn::HandleBrakeReverseInput);
			EIC->BindAction(BrakeAction, ETriggerEvent::Completed, this, &ANWHVehiclePawn::HandleBrakeReverseInput);
		}
		if (SteerAction)
		{
			EIC->BindAction(SteerAction, ETriggerEvent::Triggered, this, &ANWHVehiclePawn::HandleSteeringInput);
			EIC->BindAction(SteerAction, ETriggerEvent::Completed, this, &ANWHVehiclePawn::HandleSteeringInput);
		}
		if (HandbrakeAction)
		{
			EIC->BindAction(HandbrakeAction, ETriggerEvent::Started, this, &ANWHVehiclePawn::HandleHandbrakeStart);
			EIC->BindAction(HandbrakeAction, ETriggerEvent::Completed, this, &ANWHVehiclePawn::HandleHandbrakeStop);
		}
		if (ExitVehicleAction)
		{
			EIC->BindAction(ExitVehicleAction, ETriggerEvent::Started, this, &ANWHVehiclePawn::HandleExitVehicleInput);
		}
	}
}

FVector ANWHVehiclePawn::GetDriverDoorWorldLocation() const
{
	return GetActorTransform().TransformPosition(VehicleSpec.DriverDoorLocalOffsetCm);
}

bool ANWHVehiclePawn::EnterVehicleAsDriver(ANWHPlayerCharacter* DriverCharacter, APlayerController* PC)
{
	if (!DriverCharacter || !PC || CurrentDriver != nullptr)
	{
		return false;
	}

	CurrentDriver = DriverCharacter;
	DriverCharacter->SetActorHiddenInGame(true);
	DriverCharacter->SetActorEnableCollision(false);
	DriverCharacter->AttachToActor(this, FAttachmentTransformRules::SnapToTargetNotIncludingScale);

	PC->Possess(this);

	if (UEnhancedInputLocalPlayerSubsystem* InputSubsystem = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
	{
		if (VehicleMappingContext)
		{
			InputSubsystem->AddMappingContext(VehicleMappingContext, 1);
		}
	}

	UE_LOG(LogNoWayHome, Log, TEXT("ANWHVehiclePawn: Entered Harare RHD %s"), *VehicleSpec.DisplayName.ToString());
	return true;
}

bool ANWHVehiclePawn::ExitVehicleAsDriver()
{
	if (!CurrentDriver)
	{
		return false;
	}

	APlayerController* PC = Cast<APlayerController>(GetController());
	if (!PC)
	{
		return false;
	}

	if (UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		MoveComp->SetThrottleInput(0.0f);
		MoveComp->SetHandbrakeInput(true);
	}

	if (UEnhancedInputLocalPlayerSubsystem* InputSubsystem = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
	{
		if (VehicleMappingContext)
		{
			InputSubsystem->RemoveMappingContext(VehicleMappingContext);
		}
	}

	ANWHPlayerCharacter* ExitingDriver = CurrentDriver;
	CurrentDriver = nullptr;

	ExitingDriver->DetachFromActor(FDetachmentTransformRules::KeepWorldTransform);
	const FVector ExitLocation = GetDriverDoorWorldLocation() + FVector(0.0f, 0.0f, 45.0f);
	ExitingDriver->SetActorLocationAndRotation(ExitLocation, GetActorRotation(), false, nullptr, ETeleportType::TeleportPhysics);
	ExitingDriver->SetActorEnableCollision(true);
	ExitingDriver->SetActorHiddenInGame(false);

	PC->Possess(ExitingDriver);
	return true;
}

void ANWHVehiclePawn::ApplyVehicleSpec(const FNWHVehicleRow& Spec)
{
	VehicleSpec = Spec;
	if (UChaosWheeledVehicleMovementComponent* WheeledComp = Cast<UChaosWheeledVehicleMovementComponent>(GetVehicleMovementComponent()))
	{
		WheeledComp->Mass = Spec.MassKg;
		WheeledComp->EngineSetup.MaxTorque = Spec.MaxEngineTorqueNm;
	}
}

float ANWHVehiclePawn::GetCurrentSpeedKmh() const
{
	if (const UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		return FMath::Abs(MoveComp->GetForwardSpeed()) * 0.036f;
	}
	return 0.0f;
}

void ANWHVehiclePawn::HandleThrottleInput(const FInputActionValue& Value)
{
	if (UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		MoveComp->SetThrottleInput(Value.Get<float>());
	}
}

void ANWHVehiclePawn::HandleBrakeReverseInput(const FInputActionValue& Value)
{
	if (UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		MoveComp->SetBrakeInput(Value.Get<float>());
	}
}

void ANWHVehiclePawn::HandleSteeringInput(const FInputActionValue& Value)
{
	if (UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		MoveComp->SetSteeringInput(Value.Get<float>());
	}
}

void ANWHVehiclePawn::HandleHandbrakeStart()
{
	if (UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		MoveComp->SetHandbrakeInput(true);
	}
}

void ANWHVehiclePawn::HandleHandbrakeStop()
{
	if (UChaosVehicleMovementComponent* MoveComp = GetVehicleMovementComponent())
	{
		MoveComp->SetHandbrakeInput(false);
	}
}

void ANWHVehiclePawn::HandleExitVehicleInput()
{
	ExitVehicleAsDriver();
}
