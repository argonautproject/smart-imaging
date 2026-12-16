Instance: smart-imaging-server
InstanceOf: CapabilityStatement
Usage: #definition
Title: "SMART Imaging Access Server"
Description: "Requirements for a SMART Imaging Access FHIR endpoint."
* name = "SmartImagingAccessServer"
* status = #draft
* date = "2026-12-03"
* kind = #requirements
* fhirVersion = #4.0.1
* format = #json
* description = """
Requirements for the Imaging FHIR Server. The shared authorization arrangement and
scope mapping are specified in [Cooperating servers](specification.html#cooperating-servers)
and [Imaging permissions](specification.html#imaging-permissions). WADO-RS retrieval
is specified in [Retrieving images](specification.html#retrieving-images).
"""
* rest[0].mode = #server
* rest[0].security.description = """
FHIR requests carry a SMART access token issued by the Authorization Server configured
for the deployment. Requirements for supported authorization flows and token acquisition
are specified in [Authorization](specification.html#authorization). The required
single-token baseline and optional DPoP or per-endpoint OAuth Token Exchange arrangements
are specified in [Cooperating servers](specification.html#cooperating-servers).
Token validation and access enforcement on every request are specified in
[Imaging Server authorization](specification.html#imaging-server-authorization);
read and search permissions are specified in
[Imaging permissions](specification.html#imaging-permissions).
Discovery of supported grants through `grant_types_supported` and token-endpoint
authentication metadata is specified in [Discovery](specification.html#discovery).
Discovery of the endpoint's Patient-reference base is specified in
[Patient-reference metadata](multi-endpoint.html#patient-reference-base);
shared clinical Patient context (`authorization_details`) and user identity
considerations are specified in
[Multiple Endpoints and Cross-Server Linkage](multi-endpoint.html#endpoint-patient-context).
Clients protect tokens and limit their recipients as specified in
[Client token handling](specification.html#app-token-handling).
Retrieval accepts any currently valid token from the configured Authorization Server
that authorizes the requested access, including refreshed or newly issued tokens.
See [Retrieving images](specification.html#retrieving-images).
"""
* rest[0].resource[0].type = #ImagingStudy
* rest[0].resource[0].supportedProfile = Canonical(SmartImagingStudy)
* rest[0].resource[0].documentation = """
The server SHALL support searching ImagingStudy by Patient logical ID using relative
or absolute Patient references under FHIR reference-search rules, alone and in
combination with `identifier` (matching DICOM Study Instance UIDs and accession
numbers in both `{system}|{value}` and value-only `{value}` token forms),
and SHOULD support searching by `patient` in combination with `_lastUpdated`.
Servers supporting `patient` with `_lastUpdated` SHALL document their
timestamp-update behavior in developer documentation.

The server SHALL support `_include=ImagingStudy:endpoint` for referenced study- and
series-level Endpoints in the search Bundle. Clients SHALL resolve Endpoints
provided as response-local Bundle entries, separately addressable resources included
in the Bundle, or contained resources, including UUID URN and REST references.
The server MAY use response-local Endpoints with urn:uuid fullUrl values and SHALL
include each response-local Endpoint on the same Bundle page as each referencing
study, even without an _include request.

Study representation, resource freshness, `entered-in-error` lifecycle guidance,
released inventory, endpoint coverage, and status interpretation are specified in
[Finding studies](specification.html#finding-studies).

Searches SHALL enforce the access rules in [Finding studies](specification.html#finding-studies):
patient-context mismatches and backend requests for unauthorized patients receive
403 Forbidden. Results and included Endpoints SHALL exclude unauthorized studies
(policy-excluded studies are omitted rather than marked `entered-in-error`).
Neither authorization mode requires population-wide search.

If results are not yet available (for example, the server is querying an
underlying PACS), the server MAY respond `503` with a `Retry-After` header;
the client retries after the indicated number of seconds. When another backing
source is slow or unavailable, the server MAY instead return available study matches
with an OperationOutcome entry (`Bundle.entry.search.mode = outcome`,
`OperationOutcome.issue.code = incomplete`); each returned ImagingStudy SHALL still
describe its released inventory completely.
"""
* rest[0].resource[0].interaction[0].code = #search-type
* rest[0].resource[0].searchInclude[0] = "ImagingStudy:endpoint"
* rest[0].resource[0].searchParam[0].name = "patient"
* rest[0].resource[0].searchParam[0].definition = "http://hl7.org/fhir/SearchParameter/clinical-patient"
* rest[0].resource[0].searchParam[0].type = #reference
* rest[0].resource[0].searchParam[0].documentation = "The server SHALL support search by the standard `patient` parameter according to [Patient searches and subject references](multi-endpoint.html#patient-references), alone and in combination with `identifier`, and SHOULD support it in combination with `_lastUpdated`. Every server SHALL accept absolute clinical Patient URLs. Clients SHALL use them in split deployments. Clients and servers SHALL NOT equate logical IDs across different FHIR base URLs."
* rest[0].resource[0].searchParam[1].name = "identifier"
* rest[0].resource[0].searchParam[1].definition = "http://hl7.org/fhir/SearchParameter/clinical-identifier"
* rest[0].resource[0].searchParam[1].type = #token
* rest[0].resource[0].searchParam[1].documentation = "Used with `patient` to match a DICOM Study Instance UID (`urn:dicom:uid|urn:oid:...` or `urn:oid:...`) or an Accession Number (`{system}|{value}` or value-only `{value}`). Servers SHALL support both forms for Study Instance UIDs and accession numbers, and MAY match other study identifiers."
* rest[0].resource[0].searchParam[2].name = "_lastUpdated"
* rest[0].resource[0].searchParam[2].definition = "http://hl7.org/fhir/SearchParameter/Resource-lastUpdated"
* rest[0].resource[0].searchParam[2].type = #date
* rest[0].resource[0].searchParam[2].documentation = "SHOULD be supported with `patient` to filter studies by `ImagingStudy.meta.lastUpdated`, e.g. `_lastUpdated=gt2023-04-17T04:00:00Z`. `meta.lastUpdated` indicates when the FHIR resource last changed, which may not reflect when underlying PACS or imaging data changed or was confirmed. Supporting servers SHALL document timestamp-update behavior in developer documentation."
