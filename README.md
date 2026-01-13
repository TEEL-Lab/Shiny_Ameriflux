# GPP Response Curve Fitter

**FLUXNET Shuttle + AmeriFlux**

## Overview

This Shiny application fits empirical response curves describing the relationship between **Gross Primary Productivity (GPP)** and key environmental drivers using **FLUXNET** and **AmeriFlux** eddy covariance tower data.

The app is designed for **local execution** and supports cross-platform use on **macOS, Linux, and Windows**.

------------------------------------------------------------------------

## What This App Does

-   Downloads **FLUXNET ONEFlux daily data** using the `fluxnet-shuttle` command-line tool (when available)
-   Automatically **falls back to AmeriFlux BASE-BADM data** if FLUXNET data cannot be accessed
-   Normalizes daily GPP and fits **user-defined response curves**
-   Supports the following environmental drivers:
    -   Soil temperature
    -   Soil moisture
    -   Surface air temperature
-   Allows users to:
    -   Visualize fitted response curves
    -   Download plots
    -   Download the processed data used for fitting

------------------------------------------------------------------------

## Finding Flux Tower Site IDs

Valid Flux tower site IDs are required to download data.

Use the AmeriFlux site search to look up valid tower IDs and metadata:

<https://ameriflux.lbl.gov/sites/site-search/>

------------------------------------------------------------------------

## Local Setup Instructions

### Requirements

-   **Python 3.11–3.12**\
    \* Python ≥3.13 is currently **not compatible** with `fluxnet-shuttle`
-   **Git**
-   **R (≥4.2 recommended)**
-   **RStudio**

------------------------------------------------------------------------

## macOS / Linux Setup (Terminal)

### 1. Install dependencies

``` bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
brew install python@3.12
brew install git
```

### 2. Create a virtual environment

``` bash
python3.12 -m venv PATH/TO/APPLICATION/.venvs
source PATH/TO/APPLICATION/.venvs/bin/activate
```

### 3. Install required Python packages

``` bash
python -m pip install pandas numpy
python -m pip install git+https://github.com/fluxnet/shuttle.git
```

### 4. Verify installation

``` bash
fluxnet-shuttle --version
```

------------------------------------------------------------------------

## Windows Setup (Command Prompt — not PowerShell)

### 1. Install Python and Git

``` bat
winget install -e --id Python.Python.3.12 --scope machine
winget install -e --id Git.Git --scope machine
```

Restart Command Prompt after installation.

### 2. Create a virtual environment

``` bat
python -m venv PATH\TO\APPLICATION\.venvs
PATH\TO\APPLICATION\.venvs\Scripts\activate.bat
```

### 3. Install required Python packages

``` bat
pip install pandas numpy
pip install git+https://github.com/fluxnet/shuttle.git
```

### 4. Verify installation

``` bat
fluxnet-shuttle --version
```

------------------------------------------------------------------------

## Installing amerifluxr (Fallback Data Source)

The `amerifluxr` package is no longer hosted on CRAN and must be installed from GitHub.

### Windows users: install RTools first

<https://cran.r-project.org/bin/windows/Rtools/>

### Install amerifluxr in R

``` r
if (!require(devtools)) install.packages("devtools")
devtools::install_github("chuhousen/amerifluxr")
```

------------------------------------------------------------------------

## Using the App

1.  Activate the virtual environment before launching RStudio

``` bash
# macOS / Linux
/Users/<USERNAME>/venvs/fluxnet/bin/activate

# Windows
C:\Users\<USERNAME>\venvs\fluxnet\Scripts\activate
```

2.  Launch RStudio\
3.  Open `app.R`\
4.  Click **Run App**

------------------------------------------------------------------------

## Data Source Behavior

-   Uses **FLUXNET ONEFlux daily data** when available
-   Falls back to **AmeriFlux BASE-BADM** if Shuttle cannot be executed
-   Active data source is reported in the app interface

------------------------------------------------------------------------

## Notes & Limitations

-   Intended for **local or managed environments**
-   Not compatible with shinyapps.io

------------------------------------------------------------------------

## Citation & Attribution

FLUXNET data are distributed under the **CC-BY-4.0 license**.\
Users must provide appropriate attribution when using FLUXNET or AmeriFlux data.
