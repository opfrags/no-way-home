# No Way Home — Zimbabwe Vehicle Roster & Unreal Engine 5 Chaos Vehicle Targets

Export each vehicle from Blender as **FBX 7.4 Binary (`+X` Forward, `+Z` Up, `1.0` metric scale, Right-Hand-Drive interior, separate hinged doors & 4 wheel bones)** into its matching source folder under `NoWayHomeUE5/Content/Vehicles/` and import via `Tools/UE5Import/run_all_ue5_import.py` to generate its `SK_*` Skeletal Mesh, `DA_Vehicle_*` Chaos Wheel/Torque DataAsset, and `BP_Vehicle_*` Pawn.

| Vehicle | UE5 Content Folder | Blueprint / Chaos Class | Marketplace References (De-Badged in Blender) |
| :--- | :--- | :--- | :--- |
| Toyota HiAce / Quantum (Kombi) | `Content/Vehicles/PublicTransport/ToyotaHiAce/` | `BP_Vehicle_HiAceKombi` | [CGTrader](https://www.cgtrader.com/3d-models/hiace) · [Sketchfab](https://sketchfab.com/tags/hiace) |
| Honda Fit GE6 (Mushikashika) | `Content/Vehicles/PublicTransport/HondaFit/` | `BP_Vehicle_HondaFitGE6` | [Sketchfab](https://sketchfab.com/tags/honda-fit) · [CGTrader](https://www.cgtrader.com/3d-models/car/car/honda-fit-beae4f76-1e9d-4d77-a51e-6d4084109c5f) · [TurboSquid](https://www.turbosquid.com/3d-models/honda-fit-2012-3d-2041654) |
| Toyota Hilux (GD-6 / Double Cab) | `Content/Vehicles/BakkiesSUVs/ToyotaHilux/` | `BP_Vehicle_HiluxGD6` | [CGTrader](https://www.cgtrader.com/3d-models/toyota-hilux) · [Sketchfab](https://sketchfab.com/tags/toyota-hilux) |
| BMW E30 325is (Gusheshe — Donnybrook) | `Content/Vehicles/Motorsport/BMWE30Gusheshe/` | `BP_Vehicle_E30Gusheshe` | Custom Blender PBR / CC0 reference (`docs/visual_targets/nite02_donnybrook_burnouts.jpg`) |
| Toyota Mark X | `Content/Vehicles/ExecutiveCommercial/ToyotaMarkX/` | `BP_Vehicle_ToyotaMarkX` | [CGTrader](https://www.cgtrader.com/3d-models/car/car/toyota-mark-x-2010) |
| Toyota Aqua | `Content/Vehicles/Everyday/ToyotaAqua/` | `BP_Vehicle_ToyotaAqua` | [CGTrader](https://www.cgtrader.com/3d-models/car/car/2021-toyota-aqua-3d-model) |
| Mazda Demio | `Content/Vehicles/Everyday/MazdaDemio/` | `BP_Vehicle_MazdaDemio` | [Sketchfab](https://sketchfab.com/tags/mazda-demio) |
| Toyota Vitz | `Content/Vehicles/Everyday/ToyotaVitz/` | `BP_Vehicle_ToyotaVitz` | [Sketchfab](https://sketchfab.com/tags/toyota-vitz-eecc9cad823e422295384800d3680f26) · [CGTrader](https://www.cgtrader.com/3d-models/car/car/2014-toyota-vitz) |
| Mercedes-Benz Sprinter (ZRP Van) | `Content/Vehicles/ExecutiveCommercial/ZRP_Sprinter/` | `BP_Vehicle_ZRPSprinter` | Custom Blender PBR + ZRP Harare livery |
| 10,000L Diesel Bowser (Heavy Truck) | `Content/Vehicles/ExecutiveCommercial/DieselBowser/` | `BP_Vehicle_DieselBowser` | Custom Blender PBR + rear ladder traversal sockets (`ANIM-20`) |

## UE5 Chaos Vehicle Compliance Checklist
- **Orientation:** `+X` Forward, `+Z` Up, wheel contact patches at `Z = 0.0 cm`.
- **RHD Interior:** Modeled dashboard, steering wheel on `+Y` (right) side, seats, mirrors, translucent glass shader (`MI_VehicleGlass_Clear`), and `Socket_DriverSeat` + passenger sockets.
- **VFX & Audio:** Niagara volumetric tyre smoke (`NS_TyreSmoke_Donnybrook`) and Harare engine/kombi horn MetaSounds.
