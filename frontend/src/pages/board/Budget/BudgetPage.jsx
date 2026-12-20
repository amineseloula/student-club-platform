import { useEffect, useState } from 'react';
import Icon from '../../../components/Icon/Icon';
import PageHeader from '../../../components/PageHeader/PageHeader';
import Panel from '../../../components/Panel/Panel';
import ProgressBar from '../../../components/ProgressBar/ProgressBar';
import StatCard from '../../../components/StatCard/StatCard';
import StatusBadge from '../../../components/StatusBadge/StatusBadge';
import { financeApi } from '../../../services/authService';
import { formatDate, formatMoney, formatNumber } from '../../../utils/format';
import styles from './BudgetPage.module.css';

// The API sends exact DZD strings ("1250.00"). They become numbers here only to be displayed.
const amount = (value) => Number(value || 0);

const MESSAGES = {
  // The backend also answers "forbidden" when a finance role signed in without its second factor.
  forbidden: 'Your account cannot see finance data. Finance roles must sign in with their second factor.',
  unauthenticated: 'Please sign in again to see the budget.',
};

function isoDay(date) {
  return date.toISOString().slice(0, 10);
}

function periods(today) {
  const year = today.getUTCFullYear();
  const month = today.getUTCMonth();
  return {
    year: [`${year}-01-01`, `${year + 1}-01-01`],
    month: [isoDay(new Date(Date.UTC(year, month, 1))), isoDay(new Date(Date.UTC(year, month + 1, 1)))],
    monthName: today.toLocaleString('en-US', { month: 'long', timeZone: 'UTC' }),
  };
}

// The plan covering today, otherwise the most recent one.
function currentPlan(budgets, day) {
  const sorted = [...budgets].sort((a, b) => b.period_start.localeCompare(a.period_start));
  return sorted.find((plan) => plan.period_start <= day && day <= plan.period_end) || sorted[0] || null;
}

function LevelRow({ name, level }) {
  const limit = amount(level.limit);
  const used = amount(level.posted) + amount(level.committed);
  const percent = limit > 0 ? Math.round((used / limit) * 100) : 0;
  const isOver = used > limit;

  return (
    <li className={styles.budgetRow}>
      <div className={styles.budgetText}>
        <p className={styles.budgetName}>{name}</p>
        <p className={styles.budgetAmounts}>
          {formatNumber(used)} / {formatMoney(limit)}
        </p>
      </div>
      <div className={styles.budgetBar}>
        <ProgressBar
          value={used}
          max={limit || 1}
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
    const today = new Date();
    const { year, month, monthName } = periods(today);

    Promise.all([
      financeApi.budgets(controller.signal),
      financeApi.ledgerTotals(...year, controller.signal),
      financeApi.ledgerTotals(...month, controller.signal),
    ])
      .then(([budgets, yearTotals, monthTotals]) => {
        setState({
          status: 'ready',
          plan: currentPlan(budgets, isoDay(today)),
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
            {formatNumber(amount(yearTotals.net))} <span className={styles.heroUnit}>DZD</span>
          </p>
          <p className={styles.heroHint}>Updated on {loadedAt.toLocaleString('en-US')}</p>
        </div>
        <span className={styles.heroIcon}>
          <Icon name="wallet" size={46} strokeWidth={1.8} />
        </span>
      </section>

      <section className={styles.stats} aria-label="This month">
        <StatCard
          size="lg"
          label={`Income · ${monthName}`}
          value={formatNumber(amount(monthTotals.income))}
          unit="DZD"
          hint={`${monthTotals.postings} approved postings`}
        />
        <StatCard
          size="lg"
          label={`Expenses · ${monthName}`}
          value={formatNumber(amount(monthTotals.expense))}
          unit="DZD"
          hint="Approved postings only"
        />
        <StatCard
          size="lg"
          label="Available budget"
          value={plan ? formatNumber(amount(plan.available)) : '—'}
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
                {formatDate(plan.period_start)} – {formatDate(plan.period_end)} · limit {formatMoney(amount(plan.limit))}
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
