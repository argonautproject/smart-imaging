This page specifies endpoint discovery, authorization, study search, and DICOM retrieval. The guide supports both [SMART App Launch](#app-launch) and [SMART Backend Services](#backend-services); deployments can support either or both patterns.

Actors are defined on the [home page](index.html#actors). **Client** covers user-facing Apps and Backend Clients; **Imaging Server** refers collectively to the Imaging FHIR Server and DICOMweb Server functions.

| Actor | Responsibilities |
|---|---|
| Client | [Discover the endpoint and supported flow](#discovery-app); [obtain and protect the token](#app-token-handling); [search and resolve Endpoints](#finding-studies-app); [retrieve images](#retrieving-images-app) |
| Clinical FHIR Server | [Advertise imaging endpoints for in-band discovery](#discovery-clinical-fhir-server); [enforce access to clinical resources in Backend Services](#backend-services) |
| Authorization Server | [Support App Launch](#app-launch) or [Backend Services](#backend-services); [enable token validation](#authorization-server) |
| Imaging FHIR Server | [Validate tokens and enforce access](#imaging-server-authorization); [populate participating WADO-RS endpoints](#cooperating-servers); [search and return studies and Endpoints](#finding-studies-imaging-fhir-server) |
| DICOMweb Server | [Validate tokens and enforce access](#imaging-server-authorization); [serve authorized retrievals](#retrieving-images-dicomweb-server) |

### Discovery

The client learns the imaging endpoint and the authorization flows it supports. Discovery can be **in-band**, from the Clinical FHIR Server's SMART configuration document, or **out-of-band**, from direct configuration (an endpoint directory, a partner agreement).

<a id="discovery-app"></a>

#### Client: discovery

In-band discovery requires no per-site setup for the client; clients SHOULD prefer it when available and MAY fall back to out-of-band configuration.

The `smart-imaging-access` capability identifies the imaging interface. Clients using in-band discovery SHALL check `grant_types_supported` for the grant their authorization flow uses: `authorization_code` for App Launch or `client_credentials` for Backend Services. Out-of-band configuration MAY establish flow support. Advertising support in discovery indicates server capability, not that a particular client is authorized to access a server or resource.

<a id="discovery-clinical-fhir-server"></a>

#### Clinical FHIR Server and deployment

A Clinical FHIR Server supporting in-band discovery SHALL advertise imaging support with the capability string **`smart-imaging-access`** in its endpoint's `.well-known/smart-configuration`:

* in the top-level `capabilities` array, if that FHIR endpoint also serves `ImagingStudy` as described here, or
* in `associated_endpoints[].capabilities`, if a separate FHIR endpoint does.

**App Launch support.** For deployments supporting App Launch, the SMART configuration SHALL include `authorization_code` in `grant_types_supported` and meet SMART App Launch discovery requirements.

**Backend Services support.** For deployments supporting [Backend Services](#backend-services), the SMART configuration SHALL include `client_credentials` in `grant_types_supported` and meet SMART's [asymmetric client authentication discovery requirements](https://hl7.org/fhir/smart-app-launch/STU2.2/client-confidential-asymmetric.html#discovery-requirements). It SHOULD list `system/ImagingStudy.rs` in `scopes_supported`.

Grant types, token-endpoint authentication metadata, and `scopes_supported` appear at the top level and describe the advertised Authorization Server.

**Example.** A Clinical FHIR Server at `https://clinical.example.org/fhir` whose associated imaging endpoint is externally anchored at `https://imaging.example.org/fhir` serves this at `https://clinical.example.org/fhir/.well-known/smart-configuration`:

```js
{
  "authorization_endpoint": "https://auth.example.org/authorize",
  "token_endpoint": "https://auth.example.org/token",
  "grant_types_supported": ["authorization_code"],
  "capabilities": ["launch-standalone", "..."],
  "associated_endpoints": [
    {
      "url": "https://imaging.example.org/fhir",
      "capabilities": ["smart-imaging-access"],
      "patient_reference_base": "https://clinical.example.org/fhir"
    }
  ]
}
```

The `patient_reference_base` property identifies the FHIR base URL owning the `Patient` resources referenced by that imaging endpoint; omitting it defaults to the endpoint's own FHIR base URL. See [Patient-reference metadata and publication](multi-endpoint.html#patient-reference-base) for externally anchored endpoints, independent Patient-hosting endpoints, and deployments with multiple `smart-imaging-access` endpoints. The client discovers the imaging endpoint, its Patient namespace, and `authorization_code` support, then requests authorization from the advertised Authorization Server.

### Authorization

The client obtains SMART authorization for clinical FHIR access, `ImagingStudy` search, and DICOM retrieval, subject to the granted scopes and underlying access permissions. The guide supports [SMART App Launch](https://hl7.org/fhir/smart-app-launch/app-launch.html) and [SMART Backend Services](#backend-services). Deployments SHALL support at least one of these authorization flows and MAY support both. The [single-token baseline](#cooperating-servers) requires no separate imaging authorization or client-side token exchange.

<a id="app-token-handling"></a>

#### Client: token handling

The client SHALL protect its access token and present it only to the Authorization Server, the Clinical FHIR Server covered by its authorization, the discovered or configured Imaging FHIR Server, and SMART WADO-RS endpoints designated by that Imaging FHIR Server. The client SHALL NOT send the token to other Endpoint connection types, arbitrary references, unrelated organizations, or across cross-origin redirects.

<a id="cooperating-servers"></a>

#### Deployment: authorization across cooperating servers

Deployments SHALL support a single access token across participating Clinical FHIR, Imaging FHIR, and WADO-RS servers. The deployment establishes the participating services through SMART discovery or trusted configuration, and the Authorization Server issues tokens valid for those participants. The Imaging FHIR Server can list additional non-WADO-RS Endpoint types, and SHALL populate `dicom-wado-rs` Endpoints only for WADO-RS servers participating in that shared authorization arrangement.

*Informative audience note:* During a SMART authorization code flow, the authorization request's `aud` may identify any participating FHIR server. Each resource server still confirms that the presented token is authorized for it through the deployment's arrangement with the Authorization Server.

The Authorization Server and participating resource servers MAY offer sender-constrained tokens using [DPoP](https://www.rfc-editor.org/rfc/rfc9449) or per-endpoint tokens using [OAuth Token Exchange](https://www.rfc-editor.org/rfc/rfc8693) at client registration alongside the single-token baseline. Token-presentation instructions below describe the baseline bearer-token flow; registered stronger mechanisms follow their corresponding presentation requirements.

<a id="imaging-permissions"></a>

#### Imaging permissions

This guide defines how SMART `ImagingStudy` permissions authorize WADO-RS retrieval. The `patient/`, `user/`, and `system/` prefixes retain their patient, user, and pre-authorized-client boundaries.

| Granted permission | Authorized operations |
|---|---|
| `ImagingStudy.s` | FHIR `ImagingStudy` search |
| `ImagingStudy.r` | FHIR `ImagingStudy` read where supported, and supported WADO-RS retrieval of the authorized study content |
| `ImagingStudy.rs` | Both search and read/retrieval |

Covering wildcards have the same effect; SMART 1.0 `.read` is equivalent to `.rs`. Read permission covers supported study, series, instance, frame, metadata, and rendered retrievals. This mapping does not expand the guide's required WADO-RS operations (optional operations such as frames, metadata, and rendered remain optional) and does not authorize QIDO-RS, storage, or viewer launch. All requests remain bounded by the grant and underlying access policy.

#### App Launch

<div style="text-align: center; margin: 1.5em 0;">
<picture>
<source media="(max-width: 640px)" srcset="sequence-flow-mobile.svg"/>
<img src="sequence-flow.svg" alt="Sequence diagram: the Client authorizes with the Authorization Server, optionally queries the Clinical FHIR Server, searches ImagingStudy on the Imaging FHIR Server, and retrieves DICOM data from the DICOMweb Server; the Imaging Server validates the token with the Authorization Server via introspection" style="max-width: 100%; height: auto;"/>
</picture>
<p><em>This example shows App Launch under the single-token baseline within participating services.</em></p>
</div>

**Authorization Server.** For deployments supporting App Launch, the Authorization Server SHALL support SMART App Launch and SHALL offer scopes permitting `ImagingStudy` read access (`patient/ImagingStudy.rs`, `patient/*.rs`, or the SMART 1.0 equivalents).

**Client (App).** The App runs a standard SMART App Launch flow (for example, a standalone launch) against the Authorization Server, requesting scopes that cover imaging: `patient/ImagingStudy.rs` (SMART 2.0), `patient/ImagingStudy.read` (SMART 1.0), or a wildcard that includes it such as `patient/*.rs`.

**Example (standalone launch).** The App requests `launch/patient patient/ImagingStudy.rs offline_access` for patient context, imaging access, and a refresh token usable beyond the user's online session. The user approves sharing, and the Authorization Server grants all requested scopes in this response:

```js
{
  "access_token": "access-token-value-unguessable",
  "token_type": "Bearer",
  "expires_in": 3600,
  "scope": "launch/patient patient/ImagingStudy.rs offline_access",
  "refresh_token": "refresh-token-value-unguessable-and-long-lasting",
  "patient": "123"
}
```

The `scope` value reports the scopes actually granted, which can differ from those requested.

In the single-token baseline, the Client SHALL present a currently valid access token as a Bearer token at the authorized Clinical FHIR, Imaging FHIR, and WADO-RS endpoints.

Where user-level imaging access is supported, the Client can request `user/ImagingStudy.rs` or a wildcard covering the same interactions. The resulting access is bounded by the authorizing user's permissions.

<a id="backend-services"></a>

#### Backend Services

This mode supports Backend Clients whose access is authorized in advance by the source organization, such as a referral service retrieving images for patients it is permitted to serve. It uses ordinary patient-specific queries; it does not require bulk export or population-wide search.

**Deployment.** Deployments advertising Backend Services imaging support SHALL meet that mode's discovery, token acquisition, and access-enforcement requirements. App Launch support is not required for a Backend Services-only deployment.

**Backend Client and Authorization Server.** The Backend Client and Authorization Server SHALL follow [SMART Backend Services](https://hl7.org/fhir/smart-app-launch/STU2.2/backend-services.html), including registration, asymmetric client authentication, and the `client_credentials` grant. The Backend Client requests `system/ImagingStudy.rs`; deployments supporting this mode SHALL support that scope. A granted wildcard covering the same interactions MAY also be used. The Backend Client includes any required clinical-resource scopes in the same token request.

In the single-token baseline, the Backend Client SHALL present a currently valid access token as a Bearer token for study search and DICOM retrieval at the designated endpoints. The signed JWT used to authenticate the client at the token endpoint is not the access token and SHALL NOT be used as the bearer token for imaging requests.

**Authorization Server and participating resource servers.** In this guide, `system/ImagingStudy.rs` permits study search and retrieval of the associated DICOM data only within the Backend Client's pre-authorized access. It does not grant access to all patients or all studies. The Authorization Server and participating resource servers SHALL have an arrangement that allows them to enforce the Backend Client's applicable access restrictions consistently. How those permissions are assigned and communicated is deployment-specific.

**Patient identity.** There is no required `patient` launch context in this mode. When searching by patient, the Backend Client uses the applicable Patient reference described in [Patient references](#patient-references). Backend use of `patient/` or `user/` scopes is not defined by this mode.

**Example (non-normative).** A referral service is registered with the source organization. In this example, `Patient/123` and `Patient/456` are local to the Imaging FHIR Server. Its permissions allow study A for patient `123`, but not study B for the same patient or any studies for patient `456`. It obtains a short-lived token with `system/ImagingStudy.rs` using SMART Backend Services.

| Request under that authorization | Result |
|---|---|
| Search `ImagingStudy?patient=123&_include=ImagingStudy:endpoint` | Returns A and its endpoint; omits B |
| Obtain a new token authorizing A and retrieve A through the returned WADO-RS endpoint without repeating the search | Returns A's DICOM data |
| Request B directly through the token-protected WADO-RS endpoint | Denied; the token does not authorize B |
| Search `ImagingStudy?patient=456` | `403 Forbidden`; this patient is outside the client's authorized access |

If the service also needs clinical reports, it requests an appropriate clinical scope, such as `system/DiagnosticReport.rs`. The Clinical FHIR Server independently enforces the permissions applicable to those reports.

Retrieval of A remains subject to current authorization, including when the service refreshes its token or obtains a new token. Changing the requested study does not broaden the service's access.

<a id="authorization-server"></a>

#### Authorization Server: token validation

The Authorization Server SHALL provide a way for Imaging Servers to validate its tokens — SMART Token Introspection unless another arrangement is in place.

<a id="token-validation-and-access-enforcement-both-modes"></a>
<a id="imaging-server-authorization"></a>

#### Imaging Server: token validation and access enforcement (both modes)

These duties apply to both the Imaging FHIR Server and the WADO-RS (DICOMweb) Server.

**Trusting the token.** If the Imaging Server and Authorization Server operate as one system, this is ordinary local token validation. If they are separate systems, the Imaging Server needs a way to check tokens issued by the Authorization Server. The expected mechanism is [SMART Token Introspection](https://hl7.org/fhir/smart-app-launch/token-introspection.html):

```
POST https://auth.example.org/introspect
Content-Type: application/x-www-form-urlencoded

token=access-token-value-unguessable
```

Other trust arrangements (for example, signed tokens the Imaging Server can verify directly) MAY be used, provided the Imaging Server can enforce the checks below.

**Required token checks.** Before serving any imaging FHIR or WADO-RS request, the Imaging FHIR Server and WADO-RS Server SHALL confirm that:

1. the token is **active** (not expired or revoked), issued by the configured Authorization Server, and **authorized for use at that server**;
2. the token's **scopes cover the request** (per [Imaging permissions](#imaging-permissions)); and
3. the request is within the **authorized access**, according to the grant authorizing the request:
   * **Patient-level (`patient/`) scopes:** the patient identified by the grant's patient context SHALL be the patient whose data is requested — identified by the `patient` reference on a FHIR search, or associated with the requested study on a WADO-RS retrieval. Any additional access restrictions SHALL also be enforced.
   * **System-level (`system/`) scopes:** the server SHALL establish the client identity from validated token information and enforce that client's pre-authorized access, narrowed by the granted scopes, for the requested patient and studies.
   * **User-level (`user/`) scopes:** the server SHALL establish the authorizing user's permissions from validated token information or its trusted authorization arrangement and enforce them, narrowed by the granted scopes, for the requested patient and studies.

Patient-context matching compares patient identity, including its namespace, not raw query-string spelling. Endpoint-specific Patient authorization (`authorization_details`), externally anchored and independent Patient namespaces, and user-identity considerations are specified in [Multiple Endpoints and Cross-Server Linkage](multi-endpoint.html). Search references follow [Patient searches and subject references](multi-endpoint.html#patient-references).

Missing patient context SHALL NOT be treated as authorization for system-level access. An Imaging Server not supporting the Backend Services mode SHALL NOT grant imaging access on the basis of system scopes. An Imaging Server SHALL NOT serve data when it cannot establish the applicable permissions. For tokens carrying more than one scope, each grant retains its own context and restrictions; permissions SHALL NOT be broadened by combining the context of one grant with another grant's scope.

SMART introspection returns `client_id` and granted scopes, and patient context when it was issued. In deployments where a receiving system (such as an Imaging Server) requires information about the current user, it can retrieve information about the current user using [SMART Token Introspection](https://hl7.org/fhir/smart-app-launch/STU2.2/token-introspection.html#conditional-fields-in-the-introspection-response) as defined in the SMART App Launch specification. Introspection does not define a complete representation of a client's underlying permissions. An active token with `system/ImagingStudy.rs` is therefore insufficient on its own to establish which studies the client may access. Separate Imaging Servers need a policy lookup, shared authorization service, or another arrangement that enforces those permissions.

The Imaging Server MAY gather additional information from the Clinical FHIR Server to make an access decision — for example, using its own [SMART Backend Services](https://hl7.org/fhir/smart-app-launch/backend-services.html) credentials to fetch `Patient/123` and obtain identifiers for cross-mapping. As part of a policy lookup, the Imaging Server can also call an internal permission API to determine which studies the requesting client is permitted to access. This internal use does not imply support for backend imaging clients and SHALL NOT expand the requesting client's access. See [Imaging Identifiers](identifiers.html).

### Finding studies

The client can search `ImagingStudy` by patient on the Imaging FHIR Server to obtain study metadata, the released series and instance inventory, and retrieval Endpoints.

<a id="finding-studies-app"></a>

#### Client: study search

<a id="patient-references"></a>

The Patient referenced by `ImagingStudy.subject` follows the endpoint's `patient_reference_base` and authorization grant; Clients and servers SHALL NOT equate logical IDs across different FHIR base URLs. See [Patient searches and subject references](multi-endpoint.html#patient-references) for combined, externally anchored, and independent Imaging FHIR Server rules, and [Cross-endpoint resource linkage](multi-endpoint.html#cross-endpoint-linkage) for correlating studies, orders, reports, and clinicians across endpoints.

For the externally anchored split deployment in the discovery example, the facade's authorized Patient context identifies `https://clinical.example.org/fhir/Patient/123`. The client searches the Imaging FHIR Server using that absolute reference and asks it to include referenced Endpoints:

```
GET https://imaging.example.org/fhir/ImagingStudy?patient=https%3A%2F%2Fclinical.example.org%2Ffhir%2FPatient%2F123&_include=ImagingStudy:endpoint
Authorization: Bearer access-token-value-unguessable
```

An Endpoint may be a response-local Bundle entry, a separately addressable resource included in the Bundle, or a contained resource within an `ImagingStudy`. Clients SHALL support all three forms and resolve references using the [FHIR Bundle reference-resolution rules](https://hl7.org/fhir/R4/bundle.html#references), including UUID URNs and REST references to Bundle entries.

For this guide's retrieval flow, the client selects SMART WADO-RS Endpoints identified by `Endpoint.connectionType` system `http://terminology.hl7.org/CodeSystem/endpoint-connection-type` and code `dicom-wado-rs`. Other endpoint types, such as viewer or QIDO-RS endpoints, are not WADO-RS retrieval targets; being referenced does not authorize them to receive the client's SMART token.

For a response-local Endpoint with a `urn:uuid:...` fullUrl, the UUID identifies the Endpoint within the Bundle; it is not the retrieval address. The client resolves the selected WADO-RS Endpoint's reference and uses its HTTPS `address` as the WADO-RS base URL.

The released series and instance UIDs and SOP Classes let the client select objects and check retrieval completeness without first downloading a whole study. See [Retrieving images](#retrieving-images) for choosing a study- or series-level WADO-RS Endpoint and constructing request paths.

If the Imaging FHIR Server returns `503 Service Unavailable` with `Retry-After`, the client SHOULD wait the indicated number of seconds and repeat the identical request. A search Bundle may also include an `OperationOutcome` entry (`Bundle.entry.search.mode = outcome` with `OperationOutcome.issue.code = incomplete`) when a backing source is slow or unavailable, indicating that the returned set of study matches may be incomplete.

<a id="finding-studies-imaging-fhir-server"></a>

#### Imaging FHIR Server: study search

**Resource freshness and lifecycle.** `ImagingStudy.meta.lastUpdated` indicates the last time the FHIR `ImagingStudy` resource changed, which may not reflect the last time that underlying PACS or imaging data changed or was confirmed.

Imaging FHIR Servers that track FHIR resource lifecycle state SHOULD retain erroneous or reassigned studies with `status = entered-in-error` (without retrieval Endpoints) rather than silently removing them. Policy-excluded studies are omitted rather than marked `entered-in-error`.

**Study identifiers and accession numbers.** Every `ImagingStudy` carries its DICOM Study Instance UID in `identifier[dicomUid]` (`system = urn:dicom:uid`, `value = urn:oid:...`). When an accession number is known for a study (including from DICOM Accession Number `(0008,0050)`), the Imaging FHIR Server SHALL populate `ImagingStudy.identifier[accession]` with `type = http://terminology.hl7.org/CodeSystem/v2-0203#ACSN`, `value`, and `system` when known (for example, mapped from DICOM Issuer of Accession Number `(0008,0051)`). A study MAY carry multiple accession identifiers, and one accession number MAY appear on multiple studies. Open slicing permits additional `type.coding` entries (such as `DCM#121022`) and additional identifier slices.

**Supported searches.** The Imaging FHIR Server SHALL support searching `ImagingStudy` by Patient logical ID using relative or absolute Patient references under the [FHIR reference-search rules](https://hl7.org/fhir/R4/search.html#reference) for `patient` alone and in combination with `identifier`, and SHOULD support searching by `patient` in combination with `_lastUpdated`. The table uses the local shorthand `patient=123`.

| Query | Support | Use case |
|---|---|---|
| `patient=123` | SHALL | List the patient's studies accessible under this authorization |
| `patient=123&identifier=urn:dicom:uid\|urn:oid:1.2.3` (or `identifier=urn:oid:1.2.3`) | SHALL | Look up a study by DICOM Study Instance UID |
| `patient=123&identifier={system}\|{value}` (or `identifier={value}`) | SHALL | Look up studies for the patient by Accession Number, with or without assigning system |
| `patient=123&_lastUpdated=gt2023-04-17T04:00:00Z` | SHOULD | Filter studies by their FHIR `ImagingStudy` resource update timestamp (`meta.lastUpdated`) |

For `patient` with `identifier`, the Imaging FHIR Server SHALL support matching both DICOM Study Instance UIDs and accession numbers, accepting both `{system}|{value}` and value-only `{value}` token forms; servers MAY also match other study identifiers. Because every search is scoped to a single authorized patient, value-only accession queries remain bounded even when clinical reports or DICOM headers omit an agreed URI `system`, and one accession MAY match multiple studies.

*Informative note (FHIR R4/R5/R6 and IHE MADO):* Carrying accession numbers directly in `ImagingStudy.identifier[accession]` enables standard FHIR R4 `ImagingStudy?patient=...&identifier=...` search without requiring chained `basedOn:ServiceRequest.identifier` support. Servers MAY also populate `basedOn` (including IHE MADO's `MadoReferencedAccessionNumberIdentifier`) or dual-code `identifier[accession].type` with `DCM#121022`, without being required to duplicate accession data. See [FHIR R5](https://hl7.org/fhir/R5/imagingstudy.html#notes) and [FHIR R6 draft](https://build.fhir.org/imagingstudy.html#accession-number) for cross-version accession guidance.

An Imaging FHIR Server that supports `patient` with `_lastUpdated` SHALL document its timestamp-update behavior in its developer documentation (for example, what events update `meta.lastUpdated` and whether it reflects underlying archive changes).

The Imaging FHIR Server SHALL support `_include=ImagingStudy:endpoint` so that referenced Endpoints are returned in the search Bundle. This existing search parameter covers both `ImagingStudy.endpoint` and `ImagingStudy.series.endpoint`; no separate series-endpoint include is needed. See the [server CapabilityStatement](CapabilityStatement-smart-imaging-server.html) for the machine-readable requirements.

**Access control.** The Imaging FHIR Server SHALL enforce the checks in [Authorization](#authorization) on every search. For requests authorized by `patient/` scopes, the server SHALL return `403 Forbidden` if a supplied `patient` reference identifies a different patient from the grant's patient context. For requests authorized by `system/` scopes, the server SHALL return `403 Forbidden` if the requested patient is outside the client's authorized access. The server SHALL omit studies and included Endpoints the client is not permitted to access. These rules apply to all supported search combinations.

**Study representation and inventory.** The Imaging FHIR Server returns a searchset Bundle of `ImagingStudy` resources conforming to the [SMART ImagingStudy](StructureDefinition-smart-imaging-study.html) profile. Every study carries its **DICOM Study Instance UID** (an identifier with system `urn:dicom:uid` and a `urn:oid:...` value), its **status**, **patient** (following [Patient searches and subject references](multi-endpoint.html#patient-references)), and **modality**.

See the non-normative [Study UID assumption](identifiers.html#study-uid-assumption) for the expected study/patient association across the Imaging FHIR and DICOMweb Servers.

The Imaging FHIR Server MAY release an authorized subset of a study or series when access policy excludes other content. The Imaging FHIR Server SHALL populate every released series and instance, including `series.uid`, `series.instance.uid`, and `series.instance.sopClass`, and SHALL omit content outside the client's authorized access. Released content is content made available for DICOM retrieval under the current authorization; metadata alone does not establish release. The Imaging FHIR Server SHALL populate `series.number` and `series.instance.number` when their values are present in the source. These number elements remain `0..1` with Must Support; they can be absent when the source does not supply them.

Additional descriptive details, such as start time, series and instance counts, and further per-series metadata, help Clients present a useful study list and should be included when available. The released UID hierarchy is compatible with [IHE MADO](https://profiles.ihe.net/RAD/MADO/). MADO's optional [`MadoKeyObjectDocumentTitle` extension](https://profiles.ihe.net/RAD/MADO/StructureDefinition-MadoKeyObjectDocumentTitle.html) conveys the title of a Key Object Selection document, allowing Clients to distinguish KOS purposes.

**Endpoint coverage.** Both `ImagingStudy.endpoint` and `ImagingStudy.series.endpoint` use open slicing: the lists and their WADO-RS slices are `0..*` with Must Support. WADO-RS Endpoints conform to [SMART WADO-RS Endpoint](StructureDefinition-smart-wado-endpoint.html); other connection types are also permitted.

The Imaging FHIR Server SHALL provide a SMART WADO-RS Endpoint for every released series, directly at series level or inherited from study level. A study-level WADO-RS Endpoint covers all released series and instances. For series and instance requests, a series-level WADO-RS Endpoint overrides the study-level WADO-RS Endpoint for that series. Other series endpoint connection types do not override inherited WADO-RS coverage. Separate series-level Endpoints can provide coverage without any study-level WADO-RS Endpoint.

**Non-WADO-RS Endpoints (QIDO-RS and viewers).** Because endpoint slicing is open, an Imaging FHIR Server MAY also populate non-WADO-RS `Endpoint` resources at study or series level—for example, a DICOMweb QIDO-RS endpoint (`dicom-qido-rs`), WADO-URI (`dicom-wado-uri`), or an interactive web viewer endpoint. Listing a non-WADO-RS Endpoint does not authorize it to receive the client's SMART imaging access token (see [Client token handling](#app-token-handling)), and does not establish a viewer launch-context or QIDO-RS authorization contract; interactive viewers obtain authorization through their own launch flow. Standardized SMART viewer-launch contracts and QIDO-RS authorization profiles are deferred to future versions of this guide.

FHIR `status = available` means that instances have been associated with the study, not that they are accessible through WADO-RS. Subject to the access rules above, the Imaging FHIR Server can return known study metadata without retrieval Endpoints, including for registered or cancelled studies and for studies with `status = available` whose content is not retrievable.

**Response-local Endpoints.** The Imaging FHIR Server MAY use response-local Endpoints with a `urn:uuid:...` value in `Bundle.entry.fullUrl` and the same value in `ImagingStudy.endpoint.reference` or `ImagingStudy.series.endpoint.reference`. The Imaging FHIR Server SHALL include each response-local Endpoint on the same Bundle page as each study referencing it at either level, even when the request omits `_include`.

Worked examples:

| Example | What it demonstrates |
|---|---|
| [Contained Endpoint](ImagingStudy-imaging-study-contained-endpoint.html) | Study-level WADO-RS coverage and a complete instance inventory |
| [External Endpoint](ImagingStudy-imaging-study-external-endpoint.html) | A separately addressable WADO-RS Endpoint |
| [Response-local study-context Endpoint](Bundle-imaging-study-context-search-response.html) | A WADO-RS base URL resolved within the search Bundle |
| [Mixed endpoint types and a series override](ImagingStudy-imaging-study-mixed-endpoints.html) | WADO-RS inheritance, a direct series override, and non-WADO-RS Endpoints |
| [Series in separate archives](ImagingStudy-imaging-study-series-endpoint.html) | Two direct series Endpoints and no study-wide endpoint |
| [Authorized subset](ImagingStudy-imaging-study-authorized-subset.html) | A study whose current authorization releases a subset of its series |
| [Independent Patient namespace](ImagingStudy-imaging-study-independent-patient.html) | A study on an independent Imaging FHIR Server referencing its own `Patient` resource |
| [Registered study metadata](ImagingStudy-imaging-study-metadata-only.html) | No associated instances or retrieval Endpoints |
| [Available but unretrievable study](ImagingStudy-imaging-study-available-not-retrievable.html) | Known instances without WADO-RS access |
| [Search response Bundle](Bundle-imaging-search-response.html) | Study matches with included Endpoints |
| [Accession search response](Bundle-imaging-accession-search-response.html) | Multiple studies matching one Accession Number for a patient |
| [Incomplete search response](Bundle-imaging-search-incomplete-response.html) | Available study matches with an `OperationOutcome` reporting incomplete results |

**Delayed and incomplete search results.** Some Imaging FHIR Servers front systems that answer slowly — for example, a proxy that issues a DICOM C-FIND to a PACS on first request, or an aggregator querying multiple backing sources.

Rather than holding the connection open, the Imaging FHIR Server MAY respond:

```
HTTP/1.1 503 Service Unavailable
Retry-After: 30
```

Once results are ready, the Imaging FHIR Server responds normally with the Bundle.

When another backing source is slow or unavailable, the Imaging FHIR Server MAY instead return available study matches together with an `OperationOutcome` entry (`Bundle.entry.search.mode = outcome` and `OperationOutcome.issue.code = incomplete`) reporting that the set of study matches is incomplete. Returning an incomplete set of study matches does not relax the per-study inventory requirement: each returned `ImagingStudy` SHALL still describe its released series and instances completely.

Future versions of this guide will look to adopt asynchronous response behavior for long-running searches; implementers may wish to explore the [FHIR Asynchronous Interaction Request Pattern](https://hl7.org/fhir/async.html).

*Scaling (non-normative).* Forwarding every search to the PACS can overload it. Caching study metadata can reduce that load. Cache invalidation can use time-based rules or change feeds from the PACS or RIS. The 503/Retry-After pattern complements caching: the first request warms the cache; retries hit it. Cache underlying study metadata separately from request-specific authorization decisions. For each response, apply the current authorization and assemble Endpoint entries and references for the requesting client.

### Retrieving images

Each SMART WADO-RS Endpoint supplies a base URL in `Endpoint.address`. The client uses the released UID inventory and the applicable endpoint to retrieve a study, a series, or an individual instance with a currently valid token authorizing that access.

<a id="retrieving-images-app"></a>

#### Client: image retrieval

**Selecting an endpoint.** For a full-study request, the client uses an advertised study-level WADO-RS Endpoint. For series or instance retrieval, it uses the series-level WADO-RS Endpoint when present, otherwise the study-level WADO-RS Endpoint. A series-level override does not change which endpoint serves full-study requests.

**Constructing requests.** Clients SHALL treat `Endpoint.address` as an opaque WADO-RS base URL, preserve its path prefix when appending retrieval paths, and SHALL NOT assume that all studies share one base URL. The client removes the `urn:oid:` prefix from the study's `urn:dicom:uid` identifier value. Series and SOP Instance UIDs come directly from `series.uid` and `series.instance.uid`. The client appends the appropriate path to the selected `Endpoint.address`:

| Retrieval | Path appended to the WADO-RS base URL |
|---|---|
| Study | `/studies/{Study Instance UID}` |
| Series | `/studies/{Study Instance UID}/series/{Series Instance UID}` |
| Instance | `/studies/{Study Instance UID}/series/{Series Instance UID}/instances/{SOP Instance UID}` |

In the single-token baseline, the client SHALL send a currently valid SMART access token authorizing the requested retrieval in the `Authorization` header. The DICOMweb Server SHALL accept any currently valid token from the configured Authorization Server that authorizes that access, including refreshed or newly issued tokens. For example, a full-study request through a study-level WADO-RS Endpoint is:

```
GET https://imaging.example.org/wado-rs/studies/1.2.840.99999999.19341866.1571297684
Accept: multipart/related; type="application/dicom"; transfer-syntax=*
Authorization: Bearer access-token-value-unguessable
```

For the [study with series in separate archives](ImagingStudy-imaging-study-series-endpoint.html), the client can retrieve an instance from the second archive using:

```
GET https://archive-two.example.org/dicom-web/studies/1.2.840.99999999.20261112.2/series/1.2.840.99999999.20261112.2.2/instances/1.2.840.99999999.20261112.2.2.1
Accept: multipart/related; type="application/dicom"; transfer-syntax=*
Authorization: Bearer access-token-value-unguessable
```

**Transfer-syntax requests.** Clients express supported DICOM transfer syntaxes and preferences in the `Accept` header using `q` weights per [DICOM PS3.18 §8.7.3](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.3.html) and [§8.7.5](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.5.html). Omitting `transfer-syntax` requests uncompressed Explicit VR Little Endian (`1.2.840.10008.1.2.1`) per [PS3.18 §8.7.3.4](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.3.4.html).

Common request patterns:

* **Weighted preference list (e.g., lossless compression preferred, uncompressed fallback):**
  ```
  Accept: multipart/related; type="application/dicom"; transfer-syntax=1.2.840.10008.1.2.4.90; q=1.0, multipart/related; type="application/dicom"; transfer-syntax=1.2.840.10008.1.2.4.80; q=0.9, multipart/related; type="application/dicom"; transfer-syntax=1.2.840.10008.1.2.4.70; q=0.8, multipart/related; type="application/dicom"; transfer-syntax=1.2.840.10008.1.2.1; q=0.5
  ```
* **Uncompressed Explicit VR Little Endian:** `Accept: multipart/related; type="application/dicom"; transfer-syntax=1.2.840.10008.1.2.1` (or omit the `transfer-syntax` parameter).
* **Any server-selected transfer syntax:** `Accept: multipart/related; type="application/dicom"; transfer-syntax=*` — per [PS3.18 §8.7.3.5.2](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.3.5.2.html), the wildcard `*` indicates that the client will accept any transfer syntax the server selects.
* **Lossy for quick viewing with lossless/uncompressed fallback:** list a lossy transfer syntax at a higher `q` value with lossless or uncompressed fallbacks.

If a study- or series-level request receives `406 Not Acceptable`, the client can retry with a broader `Accept` list or retrieve individual series or instances.

**Handling inventory and UID mismatches.** Clients SHALL remain robust to (i.e., SHALL NOT fail solely because of) study- or series-level inventory or UID mismatches between a previously fetched `ImagingStudy` and a WADO-RS response — for example, when the `ImagingStudy` is out of date, released content changed between search and retrieval, or a requested lossy derivation assigns new `SOP Instance UID`s. This requirement applies to valid inventory and UID changes, not to invalid or malformed data or typographical errors.

**Optional operations.** Clients SHOULD degrade gracefully when optional operations are unavailable, using series- or instance-level retrieval, or full-study retrieval where a study-level WADO-RS Endpoint is advertised.

<a id="retrieving-images-dicomweb-server"></a>

#### DICOMweb Server: image retrieval

**Required retrieval operations.** The DICOMweb Server SHALL support series- and instance-level retrieval at every SMART WADO-RS Endpoint for the content it serves, per the [DICOMweb WADO-RS standard](https://dicom.nema.org/medical/dicom/current/output/html/part18.html).

At a SMART WADO-RS Endpoint advertised at study level, the DICOMweb Server SHALL also support full-study retrieval covering all released series and instances. Operation support does not override the token or access restrictions below.

The response returns the requested DICOM instances as a multipart body:

```
HTTP/1.1 200 OK
Content-Type: multipart/related; type="application/dicom"; boundary=...

[DICOM instances, one part each, declaring Content-Type with transfer-syntax]
```

**Transfer-syntax negotiation.** The DICOMweb Server selects the best supported transfer syntax independently for each instance according to the client's `Accept` preferences ([DICOM PS3.18 §8.7.8](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.8.html)):

* **Standard Transfer Syntax availability:** A DICOMweb Server that has instance data SHALL be able to return it in at least one Standard Transfer Syntax defined in [DICOM PS3.5](https://dicom.nema.org/medical/dicom/current/output/chtml/part05/PS3.5.html) / [PS3.6](https://dicom.nema.org/medical/dicom/current/output/chtml/part06/chapter_A.html) (i.e., private-only transfer syntaxes do not satisfy this requirement).
  * *Baseline DICOMweb transfer-syntax rules (informative):* Per [DICOM PS3.18 §8.7.3](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.3.html) (Table 8.7.3-2 and [§8.7.3.4](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.3.4.html)), if no `transfer-syntax` parameter is specified, the server returns Explicit VR Little Endian (`1.2.840.10008.1.2.1`) unless it only has access to pixel data in lossy compressed form or in a lossless compressed or encapsulated uncompressed form too large to encode in Explicit VR Little Endian. [PS3.18 §8.7.3.5.2](https://dicom.nema.org/medical/dicom/current/output/chtml/part18/sect_8.7.3.5.2.html) defines `transfer-syntax` UIDs from [PS3.6 Table A-1 (Standard Transfer Syntaxes)](https://dicom.nema.org/medical/dicom/current/output/chtml/part06/chapter_A.html#table_A-1).
* **New lossy compression:** If a DICOMweb Server applies any new lossy compression step (including decompressing and recompressing an already-lossy instance), it SHALL follow [DICOM PS3.3 §C.7.6.1.1.5](https://dicom.nema.org/medical/dicom/current/output/chtml/part03/sect_C.7.6.html#sect_C.7.6.1.1.5): setting `Lossy Image Compression (0028,2110)` to `01`, appending to multi-valued `Lossy Image Compression Ratio (0028,2112)` and `Lossy Image Compression Method (0028,2114)`, marking `Image Type` as `DERIVED`, and assigning a new `SOP Instance UID` (which will differ from `ImagingStudy.series.instance.uid`).
* **Response headers and `406 Not Acceptable`:** The DICOMweb Server SHALL declare each part's actual `transfer-syntax` in that part's `Content-Type` header (`transfer-syntax=...`) and SHALL return `406 Not Acceptable` when no accepted syntax is available. On partial match in a multi-instance request, the server MAY return `406 Not Acceptable`; structured partial-negotiation behavior is being coordinated with DICOM WG-27 alongside delayed and partial responses.

**Additional retrieval operations.** Further WADO-RS capabilities enable richer client behavior (progressive loading, thumbnails, viewing without a full download). DICOMweb Servers SHOULD support:

* **Frame-level** retrieval — `.../instances/{uid}/frames/{n}`
* **Rendered** images — `.../rendered` at study, series, or instance level
* **Metadata** — `GET /studies/{uid}/metadata` (and at series/instance level)

**Retrieval authorization.** The DICOMweb Server SHALL perform the token and access checks in [Authorization](#authorization) on every request and enforce all applicable restrictions. These checks apply to every supported retrieval, including full studies, series, instances, frames, metadata, and rendered images, whether or not the client previously searched for the study.

The DICOMweb Server SHALL NOT return DICOM data outside the authorized access. When access policy releases only an authorized subset of a study or series, the DICOMweb Server MAY return that released subset successfully on WADO-RS requests (including study- and series-level requests) without returning excluded content, or it MAY deny the request without returning DICOM data.

**Expiry and revocation.** The DICOMweb Server SHALL check token validity when accepting each request. A response authorized before expiry MAY finish after expiry. New or retried requests SHALL be checked again.

**Delayed retrieval.** If assembling released content takes time (for example, retrieving instances from a PACS via C-MOVE), the DICOMweb Server MAY respond `503 Service Unavailable` with a `Retry-After` header, as in [Finding studies](#finding-studies). This delay response applies to released content that is temporarily unavailable while being assembled, distinct from content excluded by access policy. Conventions for delayed and partial WADO-RS responses are being coordinated with DICOM WG-27.

[Implementing Study-Level Authorization](authorization-patterns.html) describes ways to distribute these decisions and checks among cooperating systems.

<a id="dicomweb-summary"></a>

#### Summary of SMART Imaging Access additions and constraints over baseline DICOMweb

*Informative summary.* SMART Imaging Access builds directly on DICOMweb WADO-RS ([DICOM PS3.18](https://dicom.nema.org/medical/dicom/current/output/html/part18.html)). To help DICOMweb server and client implementers see every delta in one place, the table below consolidates all requirements, profile constraints, authorization/policy additions, and active WG-27 coordination items across this guide. Refer to the linked normative sections above for complete conformance language.

| Area | Baseline DICOMweb (PS3.18 / PS3.3) | SMART Imaging Access requirement | Relationship |
|---|---|---|---|
| **WADO-RS retrieval paths & opaque base URL** | PS3.18 §10.4 defines WADO-RS Retrieve paths (`/studies/{uid}`, `.../series/{uid}`, `.../instances/{uid}`) under a service origin URL. | Uses standard WADO-RS multipart retrieval paths under the opaque HTTPS base URL in `Endpoint.address`; clients preserve any path prefix (for example, optional signed study context). ([Retrieving images](#retrieving-images-app)) | `Uses as-is` |
| **Required retrieval operations** | PS3.18 §10.4 defines study, series, instance, frame, bulkdata, metadata, and rendered retrieval; server support depends on conformance claims. | Server **SHALL** support series- and instance-level retrieval at every SMART WADO-RS Endpoint, and **SHALL** support full-study retrieval at any study-level SMART WADO-RS Endpoint. ([Retrieving images](#retrieving-images-dicomweb-server)) | `Profiles (tightens)` |
| **Optional retrieval operations (frames, rendered, metadata)** | PS3.18 §10.4 defines frame (`.../frames/{n}`), rendered (`.../rendered`), and metadata (`.../metadata`) retrieval resources. | Server **SHOULD** support frame-level, rendered, and metadata retrieval; clients **SHOULD** degrade gracefully when unavailable. ([Retrieving images](#retrieving-images-dicomweb-server)) | `Profiles (tightens)` |
| **Other DICOMweb services (QIDO-RS, STOW-RS, UPS-RS)** | PS3.18 defines QIDO-RS (search), STOW-RS (store), and UPS-RS alongside WADO-RS. | Not required and deferred/out of scope for SMART WADO-RS Endpoints; study and instance discovery uses FHIR `ImagingStudy` search instead. `ImagingStudy.r` permission does not authorize QIDO-RS, STOW-RS, or viewer launch. ([Imaging permissions](#imaging-permissions), [Scope](index.html#scope)) | `Profiles (tightens)` |
| **SMART Bearer auth & single-token baseline** | PS3.18 §7.4 / PS3.15 allows TLS and general HTTP auth / OAuth 2.0 without defining SMART flows or cross-server token sharing. | Server **SHALL** participate in the deployment's single-token SMART arrangement (App Launch and/or Backend Services) and accept any currently valid Bearer token from the configured Authorization Server (including refreshed or newly issued tokens); **MAY** also offer DPoP (RFC 9449) or per-endpoint OAuth Token Exchange (RFC 8693) at registration. Clients **SHALL NOT** send tokens to non-WADO-RS Endpoint types or across cross-origin redirects. ([Cooperating servers](#cooperating-servers), [Client token handling](#app-token-handling)) | `Adds (auth/policy)` |
| **Per-request token validation, scope mapping & access enforcement** | DICOMweb does not define SMART scope mapping, token introspection, or FHIR patient/user/system access binding. | On **every** supported WADO-RS request (including direct URL requests without prior search), server **SHALL** validate token status, issuer, and recipient authorization (e.g., via SMART Token Introspection), require `ImagingStudy.r` (or covering `.rs` / `.read` / wildcard; `.s` alone is insufficient), and enforce patient context (`patient/`), pre-authorized client policy (`system/`), or user permissions (`user/`). Missing patient context **SHALL NOT** be treated as `system/` access; in-flight responses authorized before expiry **MAY** finish, while new or retried requests **SHALL** be re-checked. ([Imaging Server authorization](#imaging-server-authorization), [Retrieving images](#retrieving-images-dicomweb-server)) | `Adds (auth/policy)` |
| **Authorized subset release & client mismatch robustness** | PS3.18 §10.4 returns all matching instances of a study or series (`206 Partial Content` indicates incomplete retrieval, not access-policy filtering). | Server **SHALL NOT** return unauthorized content; when access policy releases only a subset of a study or series, server **MAY** return that released subset successfully on study- or series-level WADO-RS requests (or deny the request). Clients **SHALL** remain robust to valid study-/series-level inventory or UID mismatches between `ImagingStudy` and WADO-RS responses. ([Retrieving images](#retrieving-images-app), [DICOMweb Server](#retrieving-images-dicomweb-server)) | `Adds (auth/policy)` |
| **Transfer-syntax negotiation (`Accept`, `q` weights, default syntax & `*`)** | PS3.18 §8.7.3 (Table 8.7.3-2, §8.7.3.4, §8.7.3.5.2), §8.7.5, and §8.7.8 define `Accept` negotiation, `q` weights, wildcard `*`, and Explicit VR Little Endian (`1.2.840.10008.1.2.1`) default with lossy-only / too-large exceptions. | Follows PS3.18 per-instance content negotiation without redefining `transfer-syntax=*` or mandating a SMART-specific compressed codec list. ([Retrieving images](#retrieving-images-app), [DICOMweb Server](#retrieving-images-dicomweb-server)) | `Uses as-is` |
| **Standard Transfer Syntax availability (no private-only instances)** | PS3.18 §8.7.3.5.2 references PS3.6 Table A-1 Standard Transfer Syntaxes and permits private Transfer Syntax UIDs. | A server that has instance data **SHALL** be able to return each instance in at least one Standard Transfer Syntax defined in DICOM PS3.5 / PS3.6 (private-only transfer syntaxes do not satisfy this requirement). ([Retrieving images](#retrieving-images-dicomweb-server)) | `Profiles (tightens)` |
| **New lossy compression metadata & SOP Instance UID derivation** | PS3.3 §C.7.6.1.1.5 specifies lossy derivation attributes (`(0028,2110)=01`, multi-valued `(0028,2112)` and `(0028,2114)`, `Image Type = DERIVED`, new `SOP Instance UID`). | If a server applies any new lossy compression step (including decompressing and recompressing an already-lossy instance), it **SHALL** follow PS3.3 §C.7.6.1.1.5; clients **SHALL** remain robust to the resulting new `SOP Instance UID`s. ([Retrieving images](#retrieving-images-dicomweb-server)) | `Uses as-is` |
| **Per-part `Content-Type` `transfer-syntax` parameter** | PS3.18 §8.7.3.5.2 specifies the `transfer-syntax` parameter on `application/dicom` media types (may be omitted when the default applies). | Server **SHALL** declare each multipart part's actual `transfer-syntax` in that part's `Content-Type` header (`transfer-syntax=...`). ([Retrieving images](#retrieving-images-dicomweb-server)) | `Profiles (tightens)` |
| **Unacceptable transfer syntax (`406 Not Acceptable`)** | PS3.18 §8.7.8 / HTTP returns `406 Not Acceptable` when no acceptable representation is available. | Server **SHALL** return `406 Not Acceptable` when no accepted transfer syntax is available for an instance. ([Retrieving images](#retrieving-images-dicomweb-server)) | `Uses as-is` |
| **Partial-match negotiation in multi-instance requests** | PS3.18 does not define a uniform structured response when only some instances in a study or series request match the client's `Accept` header. | On partial match in a multi-instance request, server **MAY** return `406 Not Acceptable`; structured partial-negotiation behavior is being coordinated with DICOM WG-27. ([Retrieving images](#retrieving-images-dicomweb-server)) | `Coordinating with WG-27` |
| **Delayed retrieval (`503 Service Unavailable` + `Retry-After`)** | HTTP defines `503` + `Retry-After`, but PS3.18 does not specifically profile asynchronous PACS assembly (e.g., C-MOVE warming) on WADO-RS. | When assembling released content takes time (distinct from policy denial), server **MAY** return `503 Service Unavailable` with a `Retry-After` header. Conventions for delayed and partial WADO-RS responses are being coordinated with DICOM WG-27. ([Retrieving images](#retrieving-images-dicomweb-server)) | `Coordinating with WG-27` |
