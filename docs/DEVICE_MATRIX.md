# QiblaPoint Supported Device Matrix

## Compatibility Philosophy

QiblaPoint targets **`minApiLevel="3.2.0"`** (Connect IQ System 4+) with **full-color Garmin watches** launched from ~2020 through 2026 (**97 device variants** across all major product families).

### Why `minApiLevel="3.2.0"`?
- **Broad modern coverage** without legacy complexity: natively guarantees `Application.Storage`, `WatchUi.Menu2` / `ToggleMenuItem`, modern memory budgets, and vector anti-aliasing where hardware supports it.
- **Zero legacy bloat**: deliberately excludes decade-old API 1.x/2.x watches (`fēnix 3`, `Forerunner 230/235/920XT`, `vívoactive` 1st gen), tiny 2-color monochrome semi-octagon displays (Instinct 2/Solar), Edge cycling computers, and outdoor handheld GPS units that would complicate rendering without helping prayer use cases.
- **Resolution-independent rendering**: all graphics are pure proportional vector shapes scaled cleanly to `min(width, height)` — razor-sharp on `218×218` MIP, `260×260` MIP, `360×360`–`466×466` AMOLED, and rectangular AMOLED (`Venu Sq 2`, `Venu X1`).
- **Graceful hardware degradation**: if any watch model lacks a magnetometer or compass returns `null`, QiblaPoint automatically displays **True-North Bearing Mode** (`295° WNW (N UP)`) instead of freezing or crashing.

---

## Supported Watch Families (97 Verified Product IDs)

| Series | Supported Product IDs in `manifest.xml` | Display / Resolutions | API Level |
| :--- | :--- | :--- | :--- |
| **Forerunner (AMOLED & Modern)** | `fr970`, **`fr965`**, `fr57042mm`, `fr57047mm`, `fr265`, `fr265s`, `fr170`, `fr170m`, `fr165`, `fr165m` | Round AMOLED: 360×360, 390×390, 416×416, 454×454 | 5.2 – 6.0 |
| **Forerunner (MIP)** | `fr955`, `fr945`, `fr945lte`, `fr255`, `fr255m`, `fr255s`, `fr255sm`, `fr745`, `fr245`, `fr245m`, `fr645m` | Round MIP (64-color): 218×218, 240×240, 260×260 | 3.2 – 5.2 |
| **fēnix 9 Series** | `fenix943mm`, `fenix947mm`, `fenix9pro43mm`, `fenix9pro47mm`, `fenix9pro51mm`, `fenix9prosolar47mm`, `fenix9prosolar51mm` | Round AMOLED (416–466px) & MIP Solar (260–280px) | 6.0 |
| **fēnix 8 & E Series** | `fenix843mm`, `fenix847mm`, `fenix8pro47mm`, `fenix8solar47mm`, `fenix8solar51mm`, `fenixe` | Round AMOLED (416–454px) & MIP Solar (260–280px) | 6.0 |
| **fēnix 7 / 7 Pro Series** | `fenix7`, `fenix7s`, `fenix7x`, `fenix7pro`, `fenix7spro`, `fenix7xpro`, `fenix7pronowifi`, `fenix7xpronowifi` | Round MIP (64-color): 240×240, 260×260, 280×280 | 5.2 |
| **fēnix 6 Series** | `fenix6`, `fenix6pro`, `fenix6s`, `fenix6spro`, `fenix6xpro` | Round MIP (64-color): 240×240, 260×260, 280×280 | 3.4 |
| **epix & Enduro** | `epix2`, `epix2pro42mm`, `epix2pro47mm`, `epix2pro51mm`, `enduro4`, `enduro3`, `enduro` | Round AMOLED (390–454px) & MIP (280×280) | 3.4 – 6.0 |
| **Venu Series** | `venu441mm`, `venu445mm`, `venux1`, `venu3`, `venu3s`, `venu2`, `venu2s`, `venu2plus`, `venu`, `venusq2`, `venusq2m` | Round AMOLED (360–454px) & Rect AMOLED (320×360, 448×486) | 3.3 – 6.0 |
| **vívoactive Series** | `vivoactive6`, `vivoactive5`, `vivoactive4`, `vivoactive4s` | Round AMOLED (390×390) & MIP (218–260px) | 3.3 – 6.0 |
| **Instinct AMOLED** | `instinct3amoled45mm`, `instinct3amoled50mm`, `instinctcrossoveramoled` | Round AMOLED: 390×390, 416×416 | 6.0 |
| **MARQ (Gen 1 & 2)** | `marq2`, `marq2aviator`, `marqathlete`, `marqadventurer`, `marqaviator`, `marqcaptain`, `marqcommander`, `marqdriver`, `marqexpedition`, `marqgolfer` | Round AMOLED (390×390) & MIP (240×240) | 3.4 – 5.2 |
| **Approach / Descent / D2** | `approachs7243mm`, `approachs7247mm`, `approachs7042mm`, `approachs7047mm`, `approachs50`, `descentmk343mm`, `descentmk351mm`, `descentmk2`, `descentmk2s`, `descentg2`, `d2mach2`, `d2mach2pro`, `d2mach1`, `d2airx10`, `d2air` | Round AMOLED (390–454px) & MIP (240–280px) | 3.2 – 6.0 |

> **Tip:** If your local Garmin SDK Manager does not yet have one of the newest 2026 device profiles downloaded when exporting `.iq`, open the project in VS Code and run `Monkey C: Edit Products` (or download all devices in SDK Manager) to keep `manifest.xml` aligned with your installed SDK devices.
