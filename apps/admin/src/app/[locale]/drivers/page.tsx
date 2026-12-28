import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";

import {
  type DriverList,
  formatDate,
  listPath,
  lists,
  readList,
  readPage,
  readSearch,
  searchLength,
} from "../../../lib/drivers";
import { readLocale } from "../../../lib/locale";
import { requireReviewer } from "../../../lib/staff";
import { createClient } from "../../../lib/supabase";
import { readTestNumbers } from "../../../lib/test_driver_form";
import { Unavailable } from "../unavailable";

export default async function Page({
  params,
  searchParams,
}: PageProps<"/[locale]/drivers">) {
  const locale = await readLocale(params);
  const query = await searchParams;
  const list = readList(query.list);
  const page = readPage(query.page);
  const search = readSearch(query.search);
  const path = listPath(list, page, search);
  if (!(await requireReviewer(locale))) {
    return <Unavailable locale={locale} path={path} />;
  }
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("admin_list_drivers", {
    filter: list,
    page,
    search,
  });
  if (error) return <Unavailable locale={locale} path={path} />;
  const { drivers, total, page_size } = data as unknown as DriverList;
  const lastPage = Math.max(1, Math.ceil(total / page_size));
  const text = getText(locale);
  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={text.drivers}
      body={text.driversBody}
      path={path}
    >
      {readTestNumbers(process.env) && (
        <a className="button" href={`/${locale}/drivers/new`}>
          {text.newTestDriver}
        </a>
      )}
      <form className="search" role="search" action={`/${locale}/drivers`}>
        <label htmlFor="search">{text.searchDrivers}</label>
        <input
          id="search"
          name="search"
          type="search"
          key={search}
          defaultValue={search}
          maxLength={searchLength}
          autoComplete="off"
          aria-describedby="search-hint"
        />
        <button>{text.search}</button>
        <p className="hint" id="search-hint">
          {text.searchDriversHint}
        </p>
      </form>
      <nav className="tabs" aria-label={text.status}>
        {lists.map((name) => (
          <a
            key={name}
            href={`/${locale}${listPath(name)}`}
            aria-current={name === list && !search ? "page" : undefined}
          >
            {text[`list_${name}`]}
          </a>
        ))}
      </nav>
      {drivers.length === 0 ? (
        <p>{search ? text.searchEmpty : text.driversEmpty}</p>
      ) : (
        <div className="scroll">
          <table>
            <thead>
              <tr>
                <th scope="col">{text.name}</th>
                <th scope="col">{text.area}</th>
                <th scope="col">{text.status}</th>
                <th scope="col">{text.openItems}</th>
                <th scope="col">{text.waitingSince}</th>
              </tr>
            </thead>
            <tbody>
              {drivers.map((driver) => (
                <tr key={driver.user_id}>
                  <td>
                    <a
                      className="link"
                      href={`/${locale}/drivers/${driver.user_id}`}
                    >
                      <bdi>{driver.full_name ?? text.noName}</bdi>
                    </a>
                    {driver.display_name !== driver.full_name && (
                      <p className="hint">
                        {text.displayName}: <bdi>{driver.display_name}</bdi>
                      </p>
                    )}
                  </td>
                  <td>{driver.area ? text[`area_${driver.area}`] : "–"}</td>
                  <td>{text[`status_${driver.status}`]}</td>
                  <td>{driver.pending}</td>
                  <td>
                    {/* A decided driver with nothing to review isn't waiting. */}
                    {driver.waiting_since &&
                    (driver.status === "submitted" || driver.pending > 0)
                      ? formatDate(locale, driver.waiting_since)
                      : "–"}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {(page > 1 || lastPage > 1) && (
        <nav className="pages" aria-label={text.page}>
          {page > 1 && (
            <a
              className="link"
              href={`/${locale}${listPath(list, Math.min(page - 1, lastPage), search)}`}
            >
              {text.previousPage}
            </a>
          )}
          <span>
            {text.page} <bdi dir="ltr">{`${page} / ${lastPage}`}</bdi>
          </span>
          {page < lastPage && (
            <a
              className="link"
              href={`/${locale}${listPath(list, page + 1, search)}`}
            >
              {text.nextPage}
            </a>
          )}
        </nav>
      )}
    </Shell>
  );
}
