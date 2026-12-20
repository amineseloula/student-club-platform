import { useEffect, useState } from 'react';
import Icon from '../../../components/Icon/Icon';
import PageHeader from '../../../components/PageHeader/PageHeader';
import Panel from '../../../components/Panel/Panel';
import ProgressBar from '../../../components/ProgressBar/ProgressBar';
import StatCard from '../../../components/StatCard/StatCard';
import StatusBadge from '../../../components/StatusBadge/StatusBadge';
import { financeApi } from '../../../services/authService';
import { formatDate } from '../../../utils/format';
import { algiersDay, currentPlan, formatDzd, percentOf, periods, toCents } from './budgetMath';
import styles from './BudgetPage.module.css';

const MESSAGES = {
  // The backend also answers "forbidden" when a finance role signed in without its second factor.
  forbidden: 'Your account cannot see finance data. Finance roles must sign in with their second factor.',
  unauthenticated: 'Please sign in again to see the budget.',
};

function LevelRow({ name, level }) {
  // Audit E-A16: exact centimes for amounts and the over-budget test; the percentage only draws the bar.
  const limit = toCents(level.limit);
  const used = toCents(level.posted) + toCents(level.committed);
  const share = percentOf(used, limit);
  const percent = Math.round(share);
  const isOver = used > limit;

  return (
    <li className={styles.budgetRow}>
      <div className={styles.budgetText}>
        <p className={styles.budgetName}>{name}</p>
        <p className={styles.budgetAmounts}>
          {formatDzd(used)} / {formatDzd(limit)} DZD
        </p>
      </div>
      <div className={styles.budgetBar}>
        <ProgressBar
          value={Math.min(share, 100)}
          max={100}
          tone={isOver ? 'danger' : 'success'}
          label={`${name}: ${percent}% of the budget used`}
        />
      </div>
      <span className={`${styles.percent} ${isOver ? styles.percentOver : ''}`}>
        {percent}%{isOver && <span className="visually-hidden"> — over budget</span>}
      </span>
    </li>
  );
}

export default function BudgetPage() {
  const [state, setState] = useState({ status: 'loading' });

  useEffect(() => {
    const controller = new AbortController();
    // Audit E-A16: the reporting periods and the current plan follow the Algiers calendar, like statements.
    const today = new Date();
    const day = algiersDay(today);
    const { year, month, monthName } = periods(day);

    Promise.all([
      financeApi.budgets(controller.signal),
      financeApi.ledgerTotals(...year, controller.signal),
      financeApi.ledgerTotals(...month, controller.signal),
    ])
      .then(([budgets, yearTotals, monthTotals]) => {
        setState({
          status: 'ready',
          plan: currentPlan(budgets, day),
          yearTotals,
          monthTotals,
          monthName,
          loadedAt: today,
        });
      })
      .catch((error) => {
        if (error.name === 'AbortError') return;
        setState({ status: 'error', message: MESSAGES[error.code] || 'The budget could not be loaded. Try again later.' });
      });

    return () => controller.abort();
  }, []);

  const header = (
    <PageHeader
      title="Budget"
      subtitle="Read-only view · Data managed by the treasurer."
      actions={<StatusBadge tone="info">Read-only</StatusBadge>}
    />
  );

  if (state.status !== 'ready') {
    return (
      <div className={styles.page}>
        {header}
        <p role={state.status === 'error' ? 'alert' : 'status'}>
          {state.status === 'error' ? state.message : 'Loading the budget…'}
        </p>
      </div>
    );
  }

  const { plan, yearTotals, monthTotals, monthName, loadedAt } = state;
  const events = plan
    ? plan.categories.flatMap((category) =>
        category.events.map((event) => ({ ...event, name: `${event.purpose} · ${category.label}` })),
      )
    : [];

  return (
    <div className={styles.page}>
      {header}

      <section className={styles.hero} aria-label="Net result this year">
        <div>
          <p className={styles.heroLabel}>Net result this year (approved postings)</p>
          <p className={styles.heroValue}>
            {formatDzd(toCents(yearTotals.net))} <span className={styles.heroUnit}>DZD</span>
          </p>
          <p className={styles.heroHint}>
            Updated on {loadedAt.toLocaleString('en-US', { timeZone: 'Africa/Algiers' })} (Algiers time)
          </p>
        </div>
        <span className={styles.heroIcon}>
          <Icon name="wallet" size={46} strokeWidth={1.8} />
        </span>
      </section>

      <section className={styles.stats} aria-label="This month">
        <StatCard
          size="lg"
          label={`Income · ${monthName}`}
          value={formatDzd(toCents(monthTotals.income))}
          unit="DZD"
          hint={`${monthTotals.postings} approved postings`}
        />
        <StatCard
          size="lg"
          label={`Expenses · ${monthName}`}
          value={formatDzd(toCents(monthTotals.expense))}
          unit="DZD"
          hint="Approved postings only"
        />
        <StatCard
          size="lg"
          label="Available budget"
          value={plan ? formatDzd(toCents(plan.available)) : '—'}
          unit="DZD"
          hint={plan ? 'After commitments and spending' : 'No annual plan yet'}
        />
      </section>

      <div className={styles.columns}>
        <Panel title="Budget per event">
          {events.length ? (
            <ul className={styles.list}>
              {events.map((event) => (
                <LevelRow key={event.id} name={event.name} level={event} />
              ))}
            </ul>
          ) : (
            <p>No event budget yet.</p>
          )}
        </Panel>

        <Panel title={plan ? `${plan.designation} · per category` : 'Budget per category'}>
          {plan?.categories.length ? (
            <>
              <p className={styles.transactionMeta}>
                {formatDate(plan.period_start)} – {formatDate(plan.period_end)} · limit {formatDzd(toCents(plan.limit))} DZD
              </p>
              <ul className={styles.list}>
                {plan.categories.map((category) => (
                  <LevelRow key={category.id} name={category.label} level={category} />
                ))}
              </ul>
            </>
          ) : (
            <p>No category budget yet.</p>
          )}
        </Panel>
      </div>
    </div>
  );
}
