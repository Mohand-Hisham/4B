import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";
import { notFound } from "next/navigation";
import type { ReactNode } from "react";

import {
  type Decision,
  type Driver,
  type DriverDocument,
  type Target,
  documentKinds,
  formatDate,
  isUuid,
} from "../../../../lib/drivers";
import { readLocale } from "../../../../lib/locale";
import { requireReviewer } from "../../../../lib/staff";
import { createClient } from "../../../../lib/supabase";
import { Unavailable } from "../../unavailable";
import { DecisionForm } from "./form";

function Fact({ name, children }: { name: string; children: ReactNode }) {
  return (
    <div>
      <dt>{name}</dt>
      <dd>{children}</dd>
    </div>
  );
}

export default async function Page({
  params,
  searchParams,
}: PageProps<"/[locale]/drivers/[id]">) {
  const locale = await readLocale(params);
  const { id } = await params;
  if (!isUuid(id)) notFound();
  const path = `/drivers/${id}`;
  if (!(await requireReviewer(locale))) {
    return <Unavailable locale={locale} path={path} />;
  }
  const supabase = await createClient();
  // The audit log records this call, so it runs once for each view.
  const { data, error } = await supabase.rpc("admin_get_driver", {
    user_id: id,
  });
  if (error?.message === "invalid_target") notFound();
  if (error) return <Unavailable locale={locale} path={path} />;
  const driver = data as unknown as Driver;
  const { vehicle, documents } = driver;
  const text = getText(locale);
  const { saved } = await searchParams;

  // The database refuses decisions about drafts and suspended drivers.
  const isOpen = ["submitted", "approved", "rejected"].includes(driver.status);
  const canWithdraw = isOpen || driver.status === "suspended";
  const wasRejected = driver.status === "rejected";
  const missing = documentKinds.filter((kind) =>
    documents.every((document) => document.kind !== kind),
  );

  const decision = (
    target: Target,
    targetId: string,
    subject: string,
    choice: Decision,
    hint?: string,
  ) => (
    <DecisionForm
      // A new version of a document starts with an empty form.
      key={`${targetId}-${choice}`}
      locale={locale}
      text={text}
      target={target}
      id={targetId}
      driverId={driver.id}
      decision={choice}
      label={
        {
          approved: text.approve,
          returned: text.sendBack,
          rejected: text.reject,
          withdrawn: text.withdraw,
          restored: text.restore,
        }[choice]
      }
      subject={subject}
      hint={hint}
    />
  );

  /** For a rejected part: what the driver can do about it, and how to change it. */
  const changeRejection = (
    target: Target,
    targetId: string,
    subject: string,
    expired = false,
  ) => (
    <>
      {driver.status !== "suspended" && (
        <p>{wasRejected ? text.sendBackToChange : text.canSendNew}</p>
      )}
      {isOpen && !expired && (
        <div className="decisions">
          {decision(
            target,
            targetId,
            subject,
            "restored",
            text.reasonStaffHint,
          )}
        </div>
      )}
    </>
  );

  const openLink = (
    document: DriverDocument,
    side: "front" | "back",
    label: string,
  ) => (
    // A plain link, because Next.js would load a <Link> early and the log would say
    // that somebody opened the photo.
    <a
      className="link"
      href={`/${locale}/drivers/documents/${document.id}/${side}`}
      target="_blank"
      rel="noreferrer"
      aria-label={`${label}: ${text[`document_${document.kind}`]}`}
    >
      {label}
    </a>
  );

  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={text.driverTitle}
      body={text[`status_${driver.status}`]}
      path={path}
    >
      <a className="link" href={`/${locale}/drivers`}>
        {text.backToDrivers}
      </a>
      {saved === "1" && (
        <p role="status" className="saved">
          {text.decisionSaved}
        </p>
      )}

      <section aria-labelledby="details">
        <h2 id="details">{text.details}</h2>
        <dl className="facts">
          <Fact name={text.name}>
            <bdi>{driver.full_name ?? text.noName}</bdi>
          </Fact>
          {driver.display_name && (
            <Fact name={text.displayName}>
              <bdi>{driver.display_name}</bdi>
            </Fact>
          )}
          {driver.date_of_birth && (
            <Fact name={text.dateOfBirth}>
              {formatDate(locale, driver.date_of_birth)}
            </Fact>
          )}
          {driver.area && (
            <Fact name={text.area}>{text[`area_${driver.area}`]}</Fact>
          )}
          {driver.submitted_at && (
            <Fact name={text.submittedOn}>
              {formatDate(locale, driver.submitted_at)}
            </Fact>
          )}
          {driver.review_note && (
            <Fact name={text.reasonGiven}>
              <bdi className="reason">{driver.review_note}</bdi>
            </Fact>
          )}
        </dl>
      </section>

      <section aria-labelledby="vehicle">
        <h2 id="vehicle">{text.vehicle}</h2>
        {vehicle ? (
          <>
            <p className={`badge ${vehicle.status}`}>
              {text[`status_${vehicle.status}`]}
            </p>
            <dl className="facts">
              <Fact name={text.vehicleType}>
                {text[`vehicleType_${vehicle.type}`]}
              </Fact>
              <Fact name={text.makeModel}>
                <bdi>{vehicle.make_model}</bdi>
              </Fact>
              <Fact name={text.year}>{vehicle.year}</Fact>
              <Fact name={text.colour}>
                <bdi>{vehicle.colour}</bdi>
              </Fact>
              <Fact name={text.plate}>
                <bdi>{vehicle.plate}</bdi>
              </Fact>
              {vehicle.reject_reason && (
                <Fact name={text.reasonGiven}>
                  <bdi className="reason">{vehicle.reject_reason}</bdi>
                </Fact>
              )}
            </dl>
            {driver.plate_holder && (
              <a
                className="link"
                href={`/${locale}/drivers/${driver.plate_holder}`}
              >
                {text.seePlateHolder}
              </a>
            )}
            {canWithdraw && vehicle.status === "approved" && (
              <div className="decisions">
                {decision(
                  "vehicle",
                  vehicle.id,
                  text.vehicle,
                  "withdrawn",
                  text.reasonHint,
                )}
              </div>
            )}
            {vehicle.status === "rejected" &&
              changeRejection("vehicle", vehicle.id, text.vehicle)}
            {isOpen && vehicle.status === "pending" && (
              <div className="decisions">
                {decision("vehicle", vehicle.id, text.vehicle, "approved")}
                {decision(
                  "vehicle",
                  vehicle.id,
                  text.vehicle,
                  "rejected",
                  text.reasonHint,
                )}
              </div>
            )}
          </>
        ) : (
          <p>{text.noVehicle}</p>
        )}
      </section>

      <section aria-labelledby="documents">
        <h2 id="documents">{text.documents}</h2>
        {documents.length > 0 && <p>{text.documentsNote}</p>}
        {documents.map((document) => {
          const name = text[`document_${document.kind}`];
          return (
            <article key={document.id} aria-labelledby={document.id}>
              <h3 id={document.id}>{name}</h3>
              <p className={`badge ${document.status}`}>
                {text[`status_${document.status}`]}
              </p>
              {document.expired && (
                <p className="badge rejected">{text.expired}</p>
              )}
              <dl className="facts">
                <Fact name={text.uploadedOn}>
                  {formatDate(locale, document.created_at)}
                </Fact>
                {document.issued_on && (
                  <Fact name={text.issuedOn}>
                    {formatDate(locale, document.issued_on)}
                  </Fact>
                )}
                {document.expires_on && (
                  <Fact name={text.validUntil}>
                    {formatDate(locale, document.expires_on)}
                  </Fact>
                )}
                {document.reject_reason && (
                  <Fact name={text.reasonGiven}>
                    <bdi className="reason">{document.reject_reason}</bdi>
                  </Fact>
                )}
              </dl>
              <div className="links">
                {document.has_back ? (
                  <>
                    {openLink(document, "front", text.openFront)}
                    {openLink(document, "back", text.openBack)}
                  </>
                ) : (
                  openLink(document, "front", text.openPhoto)
                )}
              </div>
              {canWithdraw && document.status === "approved" && (
                <div className="decisions">
                  {decision(
                    "document",
                    document.id,
                    name,
                    "withdrawn",
                    text.reasonHint,
                  )}
                </div>
              )}
              {document.status === "rejected" &&
                changeRejection(
                  "document",
                  document.id,
                  name,
                  document.expired,
                )}
              {isOpen && document.status === "pending" && (
                <div className="decisions">
                  {/* The database never approves an expired document. */}
                  {!document.expired &&
                    decision("document", document.id, name, "approved")}
                  {decision(
                    "document",
                    document.id,
                    name,
                    "rejected",
                    text.reasonHint,
                  )}
                </div>
              )}
            </article>
          );
        })}
        {missing.length > 0 && (
          <>
            <h3>{text.documentsMissing}</h3>
            <ul>
              {missing.map((kind) => (
                <li key={kind}>{text[`document_${kind}`]}</li>
              ))}
            </ul>
          </>
        )}
      </section>

      {driver.status === "draft" && <p>{text.draftNote}</p>}
      {driver.status === "suspended" && <p>{text.suspendedNote}</p>}
      {(driver.status === "submitted" || wasRejected) && (
        <section aria-labelledby="decision">
          <h2 id="decision">
            {wasRejected ? text.changeDecision : text.decision}
          </h2>
          {!driver.can_approve && <p>{text.approveBlocked}</p>}
          <div className="decisions">
            {driver.can_approve &&
              decision(
                "driver",
                driver.id,
                text.driverTitle,
                "approved",
                wasRejected ? text.reasonStaffHint : undefined,
              )}
            {decision(
              "driver",
              driver.id,
              text.driverTitle,
              "returned",
              text.reasonHint,
            )}
            {!wasRejected &&
              decision(
                "driver",
                driver.id,
                text.driverTitle,
                "rejected",
                text.reasonHint,
              )}
          </div>
        </section>
      )}
    </Shell>
  );
}
