In the simplest SMART Imaging Access deployment, a single FHIR endpoint serves both clinical resources (`Patient`, `DiagnosticReport`, `ServiceRequest`) and `ImagingStudy` under one FHIR base URL. Every `Patient` reference is local to that base URL, and no cross-endpoint linkage is needed.

When clinical and imaging APIs are hosted on **separate FHIR endpoints**, deployments take one of two forms (or combine both) alongside that unified baseline:

1. **Unified endpoint** — One FHIR server (`https://clinical.example.org/fhir`) hosts both clinical resources and `ImagingStudy`. `patient_reference_base` is omitted (defaults to its own base), and `ImagingStudy.subject` is local (for example, `Patient/123`).
2. **Externally anchored facade** — A separate imaging endpoint (`https://imaging.example.org/fhir`) has no `Patient` store of its own and references the Clinical FHIR Server's `Patient` records. It publishes `patient_reference_base` as `https://clinical.example.org/fhir`, and `ImagingStudy.subject` uses the absolute anchor URL (`https://clinical.example.org/fhir/Patient/123`).
3. **Independent imaging server** — A separate imaging FHIR server (`https://ris.example.org/fhir`) hosts its own `Patient` resources with its own server-local logical IDs. `patient_reference_base` is omitted (defaults to its own base), and `ImagingStudy.subject` is local (for example, `Patient/987`).

These three topologies are not equivalent for client experience. The unified endpoint and externally anchored facade give clients deterministic `Patient` references across clinical and imaging servers, whereas an independent imaging server places more burden on clients to match and track `Patient` identity across servers (especially in `user/` and `system/` workflows).

Two core rules govern these multi-endpoint topologies: FHIR logical IDs are server-local (`Patient/123` on one server never implies correspondence with `Patient/123` on another), and for single-patient (`patient/`) grants the deployment—not the Client—establishes which `Patient` record is authorized at each participating endpoint.

This page defines the normative requirements for Patient namespaces, endpoint-specific Patient authorization, Patient references, and cross-endpoint resource linkage across multiple FHIR endpoints. The [Core Workflow](specification.html) defines discovery, authorization, search, and retrieval; the [worked examples](#worked-examples) below and the [Imaging Primer](identifiers.html) are non-normative.

<a id="patient-reference-base"></a>

### Patient-reference metadata and publication

This guide defines `patient_reference_base` as an optional discovery property containing the absolute FHIR base URL of an endpoint's Patient namespace. It appears at the top level of `.well-known/smart-configuration` and alongside `url` and `capabilities` in an `associated_endpoints` entry. When omitted, it defaults to the described endpoint's own FHIR base URL.

An Imaging FHIR Server that anchors its studies to another server's Patient namespace (the externally anchored topology above) SHALL publish that anchor server's base URL as `patient_reference_base` in its discovery document. For every endpoint they describe, Clinical and Imaging FHIR Servers SHALL publish the same effective `patient_reference_base` and capabilities in their own discovery document and peer `associated_endpoints` entries.

An `associated_endpoints` array MAY list more than one `smart-imaging-access` endpoint (for example, separate radiology and cardiology archives or RIS/PACS services—externally anchored, independent, or mixed). Each entry declares its own `patient_reference_base` (defaulting to its own `url`).

<a id="facade-escape-hatch"></a>

<div class="note-to-balloters" markdown="1">

**Externally anchored facade escape hatch:** Today, an externally anchored Imaging FHIR Server uses absolute `Patient` references under its declared `patient_reference_base` for all returned studies. We will investigate—and invite ballot feedback on—whether an escape hatch is needed so a facade can fall back to facade-local logical `Patient` IDs when a patient is not managed or available in the external `patient_reference_base` system (such as imported outside priors or de-identified reference cases), and how that affects authorization and client query fan-out across clinical and imaging endpoints.

</div>

<a id="endpoint-patient-context"></a>

### Endpoint-specific Patient authorization

For `patient/` authorization involving an externally anchored endpoint or multiple FHIR endpoints, the Authorization Server SHALL bind the authorized Patient at each endpoint and communicate those bindings through SMART 2.2's experimental [`authorization_details`](https://hl7.org/fhir/smart-app-launch/STU2.2/app-launch.html#experimental-authorization-details-for-multiple-servers-exp). Each `smart_on_fhir` entry identifies the applicable FHIR base URLs in `locations` and FHIR versions in `fhirVersions`.

A bare `patient` value identifies a Patient local to the entry's `locations` base. For an externally anchored endpoint, the Authorization Server SHALL supply the absolute Patient URL under its advertised `patient_reference_base`. URL-valued `patient` context is an extension defined by this guide. An omitted per-entry context inherits the top-level context under SMART's rules; the top-level `patient` belongs to the FHIR endpoint against which authorization was requested. Discovery metadata does not rebase an inherited bare value. The externally anchored endpoint needs its explicit absolute Patient context even when it is the only authorized FHIR endpoint.

The Authorization Server SHALL grant patient-scoped access at an endpoint only when it has established that endpoint's authorized Patient binding. Imaging Servers SHALL enforce the same binding using validated token information or their trusted authorization arrangement. Client-side identifier matching does not establish or expand that grant.

Patient-context matching compares Patient identity, including its namespace. The [token validation and access-enforcement requirements](specification.html#imaging-server-authorization) apply to both Imaging FHIR and DICOMweb requests.

<a id="user-identity"></a>

### User identity across endpoints

Under SMART App Launch, an OIDC `id_token`'s `fhirUser` claim can be an absolute FHIR URL or relative to the FHIR server base URL associated with the authorization request. In multi-endpoint topologies, representing `fhirUser` as an absolute URL (for example, `https://clinical.example.org/fhir/Practitioner/456`) avoids ambiguity about which FHIR server hosts the user's resource. A `fhirUser` value identifies the user's resource on its hosting endpoint rather than serving as a cross-endpoint logical ID; correlating a clinician across separate FHIR endpoints uses a shared `Practitioner.identifier` (`system` and `value`) or an explicit absolute URL.

In deployments where a receiving system (such as an Imaging Server) requires information about the current user—for example, to enforce user-level access or record audit entries—it can retrieve information about the current user using [SMART Token Introspection](https://hl7.org/fhir/smart-app-launch/STU2.2/token-introspection.html#conditional-fields-in-the-introspection-response) as defined in the SMART App Launch specification, without relying on a client-facing `id_token`.

<a id="patient-references"></a>

### Patient searches and subject references

**Client.** The Client determines the Imaging FHIR Server's Patient namespace from [Patient-reference metadata](#patient-reference-base). For `patient/` access, the Client uses the Patient bound to that endpoint's authorization grant. For `user/` or `system/` access, the Client can obtain the applicable Patient reference from prior context or an authorized lookup at the Patient-hosting server (`Patient?identifier={system}|{value}`). Identifier-based lookup uses the identifier's system and value; zero or multiple matches need resolution before selecting a Patient.

When the `patient_reference_base` is the Imaging FHIR Server itself, the Client can search with a local logical ID (`patient=123`), a typed relative reference (`patient=Patient/123`), or the corresponding absolute URL. For an externally anchored Imaging FHIR Server, the Client SHALL use the anchor's absolute Patient URL when supplying the `patient` parameter. Relative references retain their normal FHIR resolution against the server being queried.

Where a deployment advertises multiple `smart-imaging-access` endpoints and a Client does not know out of band which endpoint holds a patient's studies, the Client queries each authorized endpoint using that endpoint's Patient namespace.

**Imaging FHIR Server.** The Imaging FHIR Server SHALL populate `ImagingStudy.subject` with a reference to the Patient in its effective `patient_reference_base`. For an external base, that reference SHALL be absolute. For its own base, the reference can be relative or absolute. Relative references in resources retain their normal FHIR resolution against the resource's hosting endpoint.

For user-level access, a launch Patient provides workflow context; the grant is bounded by the authorizing user's permissions. Backend Services has no required launch Patient and uses `system/` scopes within the client's pre-authorized access. These authorization rules are defined in the [Core Workflow](specification.html#imaging-server-authorization).

<a id="independent-server-burden"></a>

<div class="note-to-balloters" markdown="1">

**Client experience across topologies:** The unified endpoint and externally anchored facade topologies give clients deterministic `Patient` references across clinical and imaging servers, whereas an independent Patient-hosting Imaging FHIR Server places greater matching and tracking burden on clients—particularly in `user/` and `system/` workflows that must resolve `Patient` identity across servers via identifier search or `$match`. We invite ballot feedback on whether retaining all three topologies strikes the right balance between loose server coupling and predictable client behavior.

</div>

<a id="cross-endpoint-linkage"></a>

### Cross-endpoint resource linkage

A FHIR resource's `id` identifies it within its resource type and hosting FHIR base. Deployment-side matching and mapping mechanisms are outside this guide's scope.

When communicating established resource linkage across FHIR endpoints, Clients and FHIR Servers SHALL identify corresponding resources using shared FHIR business identifiers—matching `Identifier.system` and `Identifier.value` through agreed assigning-authority mappings—or an absolute reference to the target resource. They SHALL NOT infer correspondence from equal logical IDs at different FHIR base URLs.

For `user/` and `system/` access, a Client using this linkage to locate a corresponding Patient, study, order, or clinician SHALL use the applicable shared identifier or a known target reference within its authorized access.

The target server SHALL independently validate the token and authorize the requested operation. A shared identifier never grants authorization.

[SMART 2.2 `fhirContext`](https://hl7.org/fhir/smart-app-launch/STU2.2/scopes-and-launch-context.html#fhir-context) can identify a launch resource by a relative reference or a business identifier. It can appear at the top level of a token response or within an endpoint-specific `authorization_details` entry. A relative reference in an endpoint-specific entry identifies the resource at the applicable FHIR base in `locations`. A business identifier supports correlation with a separate representation at another endpoint. Launch-patient context is carried in `patient`; SMART permits Patient entries in `fhirContext` only with an explicit non-`launch` role.

<a id="shared-identifier-signaling"></a>

<div class="note-to-balloters" markdown="1">

**Signaling shared Patient identifiers:** When clinical and imaging FHIR servers host independent `Patient` resources, clients correlating patients across endpoints need to know which `Patient.identifier` types or systems are shared across cooperating servers. We will explore—and invite ballot feedback on—whether this guide should define a standardized mechanism (for example, in `CapabilityStatement` or discovery metadata) for independent Patient-hosting servers to indicate which identifier types/systems are considered shared identifiers for external matching.

</div>

<a id="worked-examples"></a>

### Worked examples (non-normative)

All examples below are non-normative and illustrate a deployment combining the clinical server (`https://clinical.example.org/fhir`, Patient `123`), an externally anchored imaging facade (`https://imaging.example.org/fhir`), and an independent Patient-hosting RIS (`https://ris.example.org/fhir`, Patient `987`) for the same person. The imaging facade can map its anchor Patient URLs to PACS records through shared registration feeds, an MPI, or an authorized backend lookup without hosting Patient resources itself.

#### Discovering the Patient namespace

The following JSON excerpts omit unrelated SMART discovery fields. Local defaults require no `patient_reference_base` property. The clinical endpoint advertises both an externally anchored facade and an independent Patient-hosting RIS at `https://clinical.example.org/fhir/.well-known/smart-configuration`:

```json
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
    },
    {
      "url": "https://ris.example.org/fhir",
      "capabilities": ["smart-imaging-access"]
    }
  ]
}
```

The facade's own document at `https://imaging.example.org/fhir/.well-known/smart-configuration` describes the same capabilities and `patient_reference_base`:

```json
{
  "authorization_endpoint": "https://auth.example.org/authorize",
  "token_endpoint": "https://auth.example.org/token",
  "grant_types_supported": ["authorization_code"],
  "capabilities": ["smart-imaging-access"],
  "patient_reference_base": "https://clinical.example.org/fhir",
  "associated_endpoints": [
    {
      "url": "https://clinical.example.org/fhir",
      "capabilities": ["launch-standalone", "..."]
    }
  ]
}
```

#### Establishing patient-scoped access

In this deployment, the Authorization Server establishes clinical Patient `123` and RIS Patient `987` as the authorized Patients for the same person. If it cannot establish the RIS binding, patient-scoped RIS access remains unauthorized. Imaging-only Clients can receive their bindings without requesting Patient demographic scopes.

In this token response example, the original authorized FHIR endpoint is `https://clinical.example.org/fhir`. The clinical entry inherits the top-level scope; the imaging entries each specify their granted imaging scope. The facade entry supplies the clinical Patient's absolute URL using this guide's extension:

```json
{
  "access_token": "access-token-value-unguessable",
  "token_type": "Bearer",
  "scope": "launch/patient patient/DiagnosticReport.rs",
  "patient": "123",
  "authorization_details": [
    {
      "type": "smart_on_fhir",
      "locations": ["https://clinical.example.org/fhir"],
      "fhirVersions": ["4.0.1"],
      "patient": "123"
    },
    {
      "type": "smart_on_fhir",
      "locations": ["https://imaging.example.org/fhir"],
      "fhirVersions": ["4.0.1"],
      "scope": "patient/ImagingStudy.rs",
      "patient": "https://clinical.example.org/fhir/Patient/123"
    },
    {
      "type": "smart_on_fhir",
      "locations": ["https://ris.example.org/fhir"],
      "fhirVersions": ["4.0.1"],
      "scope": "patient/ImagingStudy.rs",
      "patient": "987"
    }
  ]
}
```

The clinical and RIS entries supply their local Patient IDs; the facade supplies the clinical Patient URL. Each resource server obtains its endpoint-specific binding through token introspection or another trusted validation arrangement.

#### Searching with the authorized Patient reference

The Client uses the facade's absolute Patient context:

```
GET https://imaging.example.org/fhir/ImagingStudy?patient=https%3A%2F%2Fclinical.example.org%2Ffhir%2FPatient%2F123&_include=ImagingStudy:endpoint
Authorization: Bearer access-token-value-unguessable
```

The returned study has this subject:

```json
{
  "subject": {
    "reference": "https://clinical.example.org/fhir/Patient/123"
  }
}
```

At the independent RIS, the same token's RIS binding authorizes a search for its local Patient `987`:

```
GET https://ris.example.org/fhir/ImagingStudy?patient=987&_include=ImagingStudy:endpoint
Authorization: Bearer access-token-value-unguessable
```

The RIS can return `"subject": {"reference": "Patient/987"}` (see [Independent Patient namespace](ImagingStudy-imaging-study-independent-patient.html)). For the unified topology, the corresponding local query is `ImagingStudy?patient=123`, with `"subject": {"reference": "Patient/123"}`.

#### User- and system-scoped Patient lookup

A Client with Patient search permission at the RIS can search `Patient?identifier=http%3A%2F%2Fhospital.example.org%2Fmrn%7CMRN-12345` and use the matched RIS Patient reference, `Patient/987`. For the facade, an authorized lookup occurs at its clinical Patient anchor and yields `https://clinical.example.org/fhir/Patient/123`. The workflow resolves zero or multiple matches before selecting a Patient. The imaging query uses the resulting Patient reference within the Client's imaging permission.

#### Launch context and study linkage

**Endpoint-specific resource reference.** When the imaging resource's logical ID is known, the Authorization Server can supply it in that endpoint's context:

```json
{
  "authorization_details": [
    {
      "type": "smart_on_fhir",
      "locations": ["https://imaging.example.org/fhir"],
      "fhirVersions": ["4.0.1"],
      "scope": "patient/ImagingStudy.rs",
      "patient": "https://clinical.example.org/fhir/Patient/123",
      "fhirContext": [
        {
          "reference": "ImagingStudy/42"
        }
      ]
    }
  ]
}
```

This context identifies `https://imaging.example.org/fhir/ImagingStudy/42` directly.

**Identifier-based correlation.** A clinical launch can instead supply shared study and order identifiers for locating corresponding resources at another endpoint:

```json
{
  "fhirContext": [
    {
      "type": "ImagingStudy",
      "identifier": {
        "system": "urn:dicom:uid",
        "value": "urn:oid:1.2.840.113619.2.55.3.604688435.123.1"
      }
    },
    {
      "type": "ServiceRequest",
      "identifier": {
        "system": "http://ris.example.org/accession",
        "value": "ACC-2026-0042"
      }
    }
  ]
}
```

Using the study identifier and the facade's authorized Patient context, the Client searches:

```
GET https://imaging.example.org/fhir/ImagingStudy?patient=https%3A%2F%2Fclinical.example.org%2Ffhir%2FPatient%2F123&identifier=urn%3Adicom%3Auid%7Curn%3Aoid%3A1.2.840.113619.2.55.3.604688435.123.1&_include=ImagingStudy:endpoint
Authorization: Bearer access-token-value-unguessable
```

The returned study can have a different logical ID from an `ImagingStudy` at the Clinical FHIR Server. Its shared Study Instance UID supplies the correlation. The Imaging FHIR Server independently authorizes the search and returns only permitted studies and Endpoints. A launch context containing `DiagnosticReport/42` instead leads the Client to that report at its originating endpoint and then to its study or order linkage.
