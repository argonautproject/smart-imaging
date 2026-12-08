**SMART Imaging Access lets a client retrieve clinical records, imaging-study metadata, and DICOM images under one SMART authorization arrangement.**

This helps patients gather their own records, supports second opinions, streamlines research data donation, and lets clinicians pull studies into their preferred viewers. It also supports [cross-organization exchange](networks.html) of diagnostic-quality images.

The guide supports both [SMART App Launch](specification.html#app-launch), for user-facing authorization, and [SMART Backend Services](specification.html#backend-services), for pre-authorized clients. Deployments can support either or both patterns. Neither requires a separate imaging authorization step.

<div style="text-align: center; margin: 1.5em 0;">
<picture>
<source media="(max-width: 640px)" srcset="system-map-mobile.svg"/>
<img src="system-map.svg" alt="System map: a client authorizes with the Authorization Server, optionally queries the Clinical FHIR Server, and uses the Imaging Server for study metadata and DICOM data; the Imaging Server validates tokens through the Authorization Server's introspection endpoint" style="max-width: 100%; height: auto;"/>
</picture>
<p><em>The diagram illustrates App Launch under the single-token baseline. Both authorization modes accept currently valid tokens authorizing the requested search or retrieval, including refreshed or newly issued tokens. These roles may be implemented by one product or multiple cooperating products. The dashed connection shows token validation using SMART Token Introspection.</em></p>
</div>

### How it works

1. **Discover** — The client finds the imaging endpoint, either from the clinical FHIR endpoint's `.well-known/smart-configuration` or out-of-band configuration. ([Discovery](specification.html#discovery))
2. **Authorize** — The client completes SMART App Launch and receives an access token with patient context. Where Backend Services is supported, a pre-authorized client instead obtains a system-scoped token through SMART Backend Services. ([Authorization](specification.html#authorization))
3. **Query clinical data** *(optional)* — The client uses the token against the Clinical FHIR Server — for example, to fetch the Patient resource or imaging DiagnosticReports.
4. **Find studies** — The client searches the imaging endpoint for study metadata, the released series and instance inventory, and retrieval Endpoints. ([Finding studies](specification.html#finding-studies))
5. **Fetch images** — The client retrieves selected series or instances, or a whole study where a study-level WADO-RS Endpoint is advertised, presenting a currently valid SMART access token. ([Retrieving images](specification.html#retrieving-images))

### Actors

This guide uses the following actor names throughout:

* **Client** — an application or service accessing clinical and imaging data. User-facing **Apps** (patient- or provider-facing) connect through SMART App Launch; pre-authorized **Backend Clients** connect through SMART Backend Services. Unless stated otherwise, the guide's discovery, search, retrieval, and token-handling requirements apply to both.
* **Backend Client** — a Client using SMART Backend Services, with access authorized in advance rather than through a user-facing launch. Backend Clients can act within the source organization or on behalf of an external organization.
* **Authorization Server** — the SMART authorization server configured for the deployment. It supports client registration, token issuance, and token validation for participating resource servers. Depending on the supported modes, it provides App Launch authorization and refresh, Backend Services token issuance for pre-authorized clients, or both. It may be provided by an EHR or another service.
* **Clinical FHIR Server** — a FHIR service exposing clinical resources such as `Patient`, `DiagnosticReport`, and `ServiceRequest`. Its SMART configuration can advertise imaging endpoints. A client may query it for clinical data as part of an imaging workflow.
* **Imaging Server** — the collective term for two cooperating functions:
    * **Imaging FHIR Server** — serves `ImagingStudy` metadata and the complete released series and instance inventory, with study- or series-level WADO-RS Endpoints for retrieval.
    * **DICOMweb Server** — provides WADO-RS retrieval through those endpoints and enforces the applicable retrieval authorization.

These are functional roles, not product categories. One product may implement several roles, or cooperating products may implement them separately. For example, an EHR, imaging platform, or adapter could provide Imaging FHIR; a PACS, archive service, or gateway could provide DICOMweb; and an EHR or a standalone authorization service could provide the Authorization Server. “DICOMweb Server” here refers to the WADO-RS retrieval functionality described in this guide.

[Implementing Study-Level Authorization](authorization-patterns.html) illustrates how these functions can share policy decisions and enforce access to individual studies.

In U.S. certified deployments, the Authorization Server role can be supplied by the authorization capabilities of a Health IT Module certified to [§170.315(g)(10)](https://healthit.gov/test-method/standardized-api-for-patient-and-population-services-acb-atl/). Deploying SMART Imaging Access also requires configuring the participating services to support the imaging discovery, scopes, and token validation described in this guide. This guide defines technical roles and interfaces without requiring changes to certification categories.

### Scope

See [Connecting Organizations](networks.html) for how this guide can serve as a building block for image exchange between health systems.

In scope:

* Discovering an imaging endpoint through SMART configuration or direct configuration
* Authorizing participating Clinical FHIR, Imaging FHIR, and WADO-RS servers under a single-token baseline (with optional DPoP or per-endpoint OAuth Token Exchange at registration) and server-side token validation (for example, via [SMART Token Introspection](https://hl7.org/fhir/smart-app-launch/token-introspection.html))
* Mapping `ImagingStudy` read permissions to supported WADO-RS retrieval operations
* Searching `ImagingStudy` by patient and retrieving DICOM data via WADO-RS
* Establishing Patient namespaces (`patient_reference_base`), endpoint-specific Patient bindings (`authorization_details`), and business-identifier linkage across cooperating FHIR endpoints ([Multiple Endpoints and Cross-Server Linkage](multi-endpoint.html))
* Backend Services access, with system scopes and enforcement of each client's pre-authorized permissions

Out of scope (for now):

* Writing or uploading imaging data
* DICOM capabilities beyond the retrieval and transfer-syntax requirements in [Retrieving images](specification.html#retrieving-images)
* Standardized QIDO-RS authorization profiles and SMART-launchable web viewer launch contracts (servers may list non-WADO-RS Endpoints such as QIDO-RS or interactive viewers via open slicing, without granting them the client's SMART imaging token)
* Cross-organization trust agreements, patient matching, record location, and destination-system import workflows

### Relationship to IHE MADO

[IHE MADO (Manifest-based Access to DICOM Objects)](https://profiles.ihe.net/RAD/MADO/) focuses on **document- and manifest-based exchange** (packaging study inventories as shareable imaging manifests), whereas SMART Imaging Access focuses on **RESTful API access** (SMART discovery and authorization, live FHIR R4 `ImagingStudy` search, and direct WADO-RS retrieval). Because they address different exchange patterns, this guide does not take a normative dependency on MADO profiles—while keeping its released `ImagingStudy` UID hierarchy compatible with MADO so servers supporting both can include optional MADO elements (such as `MadoKeyObjectDocumentTitle`, `basedOn` order references, or `DCM#121022` alongside `v2-0203#ACSN` on `identifier[accession]`).

### History

This guide grew out of the [Sync for Science (S4S) Imaging specification](https://github.com/sync-for-science/imaging), developed by the SMART team for the NIH *All of Us* research program, and continues under the Argonaut Project.

### Dependencies

This guide builds on the protocol requirements in [SMART App Launch 2.2](https://hl7.org/fhir/smart-app-launch/STU2.2/) for authorization, discovery, Backend Services, and token introspection. Its FHIR profiles constrain FHIR R4 `ImagingStudy` and `Endpoint`; they do not reference artifacts from the SMART App Launch FHIR package.

FHIR package dependencies are listed below.

{% include dependency-table.xhtml %}

{% include globals-table.xhtml %}

### Cross-version analysis

{% include cross-version-analysis.xhtml %}

### Intellectual property statements

{% include ip-statements.xhtml %}
