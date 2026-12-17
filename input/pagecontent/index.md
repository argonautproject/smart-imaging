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

<div class="note-to-balloters" markdown="1">

This draft invites ballot feedback on four specific design questions:

1. **IHE MADO alignment** ([Relationship to IHE MADO](#relationship-to-ihe-mado)) — whether V1 should remain compatible with MADO without taking a normative dependency, or introduce tighter alignment.
2. **Externally anchored facade escape hatch** ([Multiple Endpoints](multi-endpoint.html#facade-escape-hatch)) — whether an externally anchored Imaging FHIR Server should allow local `Patient` fallback when a patient is not managed in the Clinical FHIR Server.
3. **Client experience across topologies** ([Multiple Endpoints](multi-endpoint.html#independent-server-burden)) — whether supporting all three multi-endpoint topologies strikes the right balance between server decoupling and client matching burden.
4. **Signaling shared Patient identifiers** ([Multiple Endpoints](multi-endpoint.html#shared-identifier-signaling)) — whether independent Patient-hosting servers should have a standard way to indicate which `Patient.identifier` systems are shared across cooperating endpoints.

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

[IHE MADO (Manifest-based Access to DICOM Objects)](https://profiles.ihe.net/RAD/MADO/) defines a **document- and manifest-based** exchange model—packaging study inventories as FHIR R4 Document Bundles or DICOM Key Object Selection (KOS) manifests distributed over IHE MHD/XDS infrastructures, while leaving user authentication and authorization out of scope. SMART Imaging Access defines a **RESTful API and authorization** model—SMART discovery, live FHIR R4 `ImagingStudy` search scoped by SMART permissions (`patient/`, `user/`, `system/`), and direct DICOMweb WADO-RS retrieval.

Because both guides share FHIR R4 `ImagingStudy` UID hierarchies and WADO-RS (`dicom-wado-rs`) retrieval, they are compatible without requiring a normative dependency on one another:

* **Dual-conformant servers:** Open slicing on `ImagingStudy.identifier`, `endpoint`, `series.endpoint`, and `series.instance` lets an Imaging FHIR Server populate MADO elements and extensions (such as `DCM#110180` on Study Instance UID, `MadoRetrieveLocationUIDExtension` on series WADO-RS Endpoints, `MadoWebViewerEndpoint`, `MadoKeyObjectDocumentTitle`, `MadoNumberOfFrames`, or `basedOn` order references) and expose the same study inventory in MADO Document Bundles for MHD/XDS workflows.
* **Additional conformance obligations under a normative MADO v1.0.0 dependency:** Adopting `ihe.rad.mado` v1.0.0 normatively would add MHD/XDS document-exchange requirements across SMART Imaging Access deployments:
    * *Discovery and packaging:* two-step MHD `DocumentReference` search (`ITI-67`/`ITI-68`, four custom SearchParameters, R5 backport extensions, and sharing `patient/DocumentReference.rs` with clinical notes) plus `Bundle`/`Composition`/`Device` manifest packaging with non-empty XHTML narrative.
    * *Study and endpoint constraints:* mandatory displayable `procedureCode` (`mado-reqproc-1`), per-series `series.endpoint:wado` and `series.instance` lists (excluding study-level WADO-RS inheritance and metadata-only or non-retrievable studies), `MadoRetrieveLocationUIDExtension`, and placeholder `http://notspecified` URLs with external location lookup.
    * *Formats, groupings, and dependencies:* dual DICOM KOS / FHIR manifest formats, identifier constraints (`DCM#110180` on Study UID; `basedOn`/`ServiceRequest` accession requiring a `system` URI), IHE ATNA and Consistent Time (CT) actor groupings, and seven external FHIR package dependencies at Trial Implementation status with authentication and authorization outside MADO's scope.

For a structured side-by-side summary with citations to `ihe.rad.mado` v1.0.0 and MADO Rev. 1.2 TI, see [Initial Analysis: Normative IHE MADO Dependency in SMART Imaging Access (PDF)](mado-comparison-initial-analysis.pdf).

<div class="note-to-balloters" markdown="1">

**IHE MADO alignment:** The working group seeks feedback on whether maintaining FHIR `ImagingStudy` and WADO-RS compatibility *without* a normative dependency on [IHE RAD MADO](https://profiles.ihe.net/RAD/MADO/) is the right posture for V1, or whether specific additional alignment (for example, profile constraints, optional extensions, or a formal MADO dependency) is warranted—and how any added conformance requirements (summarized in the [initial MADO dependency analysis (PDF)](mado-comparison-initial-analysis.pdf)) would affect patient-facing apps, EHRs, and imaging servers.

</div>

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
