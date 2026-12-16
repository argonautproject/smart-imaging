### One Patient namespace per deployment

The Clinical FHIR Server hosts the Patient records used for SMART Imaging Access. Every participating Imaging FHIR Server SHALL use that same Patient namespace for study searches and `ImagingStudy.subject`. These roles can be implemented by an EHR, a radiology information system (RIS), or another service.

| Configuration | Example study search | Example `ImagingStudy.subject.reference` |
|---|---|---|
| Unified (one FHIR base for both roles) | `ImagingStudy?patient=123` | `Patient/123` |
| Split (separate FHIR bases) | `ImagingStudy?patient=https://clinical.example.org/fhir/Patient/123` | `https://clinical.example.org/fhir/Patient/123` |

The deployment SHALL resolve the clinical Patient reference to the corresponding imaging records. For example, an RIS may know clinical Patient `123` as local Patient `987`. The RIS can keep its own FHIR API and implement the mapping in a facade that participates in SMART Imaging Access. Clients need no RIS Patient ID. The deployment chooses how to maintain the mapping and SHALL disclose only records it can associate with the requested Patient and authorize for the caller.

<a id="patient-reference-base"></a>

### Patient-reference metadata and publication

`patient_reference_base` gives the absolute FHIR base URL of the Clinical FHIR Server. In SMART discovery it applies to the endpoint described by the top-level document or by an individual `associated_endpoints` entry. Omission defaults to the described endpoint's own FHIR base URL.

A separate Imaging FHIR Server SHALL publish `patient_reference_base` in its own `.well-known/smart-configuration`. Servers listing that endpoint in `associated_endpoints` SHALL include the same value there. All descriptions of an endpoint SHALL agree on its effective Patient base and capabilities. Out-of-band configuration SHALL establish the same Patient base.

A deployment MAY advertise multiple `smart-imaging-access` endpoints sharing this base. When the Client does not know which holds the studies, it queries each authorized endpoint using the same clinical Patient reference.

<a id="endpoint-patient-context"></a>

### Patient context and authorization

The authorization request's `aud` can identify any participating FHIR server. It does not establish the Patient namespace. A bare SMART `patient` ID is local to the FHIR base for which it was issued. Clients SHALL NOT reinterpret a bare ID from another base as a clinical Patient ID.

For `patient/` access the Authorization Server SHALL establish one authorized clinical Patient across participating servers. At a unified endpoint, ordinary SMART patient context suffices. For each authorized split Imaging FHIR Server, the Authorization Server SHALL supply the absolute clinical Patient URL in the `patient` field of the applicable [SMART 2.2 experimental `authorization_details`](https://hl7.org/fhir/smart-app-launch/STU2.2/app-launch.html#experimental-authorization-details-for-multiple-servers-exp) entry. This applies even when authorization starts at the imaging endpoint and only imaging access is granted. URL-valued `patient` in that entry is an extension defined by this guide. Each `smart_on_fhir` entry identifies its FHIR bases in `locations` and versions in `fhirVersions`.

The Client SHALL use this explicit reference for split imaging access. It SHALL NOT substitute an inherited bare ID or use conflicting Patient contexts. The same representation applies when the grant supplies launch Patient context for a split imaging endpoint under `user/` scopes. A launch Patient provides workflow context for `user/` access. Backend Services (`system/`) has no required launch Patient.

Each Imaging Server SHALL enforce the applicable grant and access policy using validated token information or its trusted authorization arrangement, including on direct WADO-RS requests. A Patient URL alone conveys no permission. See [Imaging Server authorization](specification.html#imaging-server-authorization).

<a id="user-identity"></a>

### User identity across endpoints

Under SMART App Launch, an OIDC `id_token`'s `fhirUser` claim can be an absolute FHIR URL or relative to the FHIR server base URL associated with the authorization request. In multi-endpoint topologies, representing `fhirUser` as an absolute URL (for example, `https://clinical.example.org/fhir/Practitioner/456`) avoids ambiguity about which FHIR server hosts the user's resource. A `fhirUser` value identifies the user's resource on its hosting endpoint rather than serving as a cross-endpoint logical ID; correlating a clinician across separate FHIR endpoints uses a shared `Practitioner.identifier` (`system` and `value`) or an explicit absolute URL.

[SMART Token Introspection](https://hl7.org/fhir/smart-app-launch/STU2.2/token-introspection.html#conditional-fields-in-the-introspection-response) requires `iss` and `sub` and recommends `fhirUser` when the original token response included an `id_token`. Without one, those claims are not guaranteed. A separate Imaging Server may need a trusted policy service to establish the user's permissions.

<a id="patient-references"></a>

### Patient searches and subject references

A Client that already has a clinical Patient reference can use it directly. Without Patient context, a `user/` or `system/` Client might start with demographics or a business identifier and obtain a reference through an authorized search or matching workflow. Initial patient identification is outside this guide's scope. Imaging access alone does not grant Patient search permissions.

Every Imaging FHIR Server SHALL accept the absolute clinical Patient URL in the `patient` search parameter and SHALL populate `ImagingStudy.subject` with a reference to that Patient.

* **Unified:** The server SHALL also accept a local ID (`123`) or typed relative reference (`Patient/123`). The subject reference MAY be relative or absolute.
* **Split:** The Client SHALL use the absolute clinical Patient URL for `patient`. The server SHALL use that absolute URL for `ImagingStudy.subject.reference`. Relative references still resolve against the hosting server.

<a id="cross-endpoint-linkage"></a>

### Cross-endpoint resource linkage

A FHIR resource's `id` identifies it within its resource type and hosting FHIR base. Deployment-side matching and mapping mechanisms are outside this guide's scope.

When communicating established resource linkage across FHIR endpoints, Clients and FHIR Servers SHALL identify corresponding resources using shared FHIR business identifiers—matching `Identifier.system` and `Identifier.value` through agreed assigning-authority mappings—or an absolute reference to the target resource. They SHALL NOT infer correspondence from equal logical IDs at different FHIR base URLs.

For `user/` and `system/` access, a Client using this linkage to locate a corresponding study, order, or clinician SHALL use the applicable shared identifier or a known target reference within its authorized access.

The target server SHALL independently validate the token and authorize the requested operation. A shared identifier never grants authorization.

[SMART 2.2 `fhirContext`](https://hl7.org/fhir/smart-app-launch/STU2.2/scopes-and-launch-context.html#fhir-context) can identify a launch resource by a relative reference or a business identifier. It can appear at the top level of a token response or within an endpoint-specific `authorization_details` entry. A relative reference in an endpoint-specific entry identifies the resource at the applicable FHIR base in `locations`. A business identifier supports correlation with a separate representation at another endpoint. Launch-patient context is carried in `patient`; SMART permits Patient entries in `fhirContext` only with an explicit non-`launch` role.

<a id="worked-examples"></a>

### Worked examples (non-normative)

The following examples are informative. The clinical endpoint hosts Patient `123`. The imaging facade translates that reference to RIS record `987` internally.

#### Discovering the Patient namespace

The clinical discovery document lists the imaging facade. The facade also publishes the clinical base so a client starting there can identify the Patient namespace.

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

#### Starting at the imaging endpoint

The Client requests `aud=https://imaging.example.org/fhir` and receives imaging access only. In this proposal the imaging entry carries the Patient context even for a single imaging endpoint. There is no top-level local Patient ID in this example. The Client uses the URL as supplied, without constructing it from `aud` or reading Patient demographics.

```json
{
  "scope": "launch/patient patient/ImagingStudy.rs",
  "authorization_details": [
    {
      "type": "smart_on_fhir",
      "locations": ["https://imaging.example.org/fhir"],
      "fhirVersions": ["4.0.1"],
      "patient": "https://clinical.example.org/fhir/Patient/123"
    }
  ]
}
```

#### Starting at the clinical endpoint

With `aud=https://clinical.example.org/fhir`, the clinical context can use the local ID `123`. The imaging entry identifies the same Patient by absolute URL.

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
    }
  ]
}
```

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
