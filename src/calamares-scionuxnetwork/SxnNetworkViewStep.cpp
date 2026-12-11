/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Scionux Calamares view module: scionuxnetwork — ViewStep implementation
 */
#include "SxnNetworkViewStep.h"

#include "Config.h"

#include "utils/Logger.h"
#include "utils/Variant.h"

#include <QVariantMap>

CALAMARES_PLUGIN_FACTORY_DEFINITION( SxnNetworkViewStepFactory, registerPlugin< SxnNetworkViewStep >(); )

SxnNetworkViewStep::SxnNetworkViewStep( QObject* parent )
    : Calamares::QmlViewStep( parent )
    , m_config( new Config( this ) )
{
    // Re-evaluate Next whenever connectivity / skip state changes. A lambda keeps
    // us decoupled from nextStatusChanged(bool)'s exact arity.
    connect( m_config, &Config::completeChanged, this, [ this ] { emit nextStatusChanged( isNextEnabled() ); } );
}

SxnNetworkViewStep::~SxnNetworkViewStep() {}

QString
SxnNetworkViewStep::prettyName() const
{
    return tr( "Network" );
}

bool
SxnNetworkViewStep::isNextEnabled() const
{
    return m_config->isComplete();
}

bool
SxnNetworkViewStep::isBackEnabled() const
{
    return false;  // first page in the sequence — nothing to go back to
}

bool
SxnNetworkViewStep::isAtBeginning() const
{
    return true;
}

bool
SxnNetworkViewStep::isAtEnd() const
{
    return true;
}

Calamares::JobList
SxnNetworkViewStep::jobs() const
{
    return Calamares::JobList();  // connectivity only — contributes no install jobs
}

void
SxnNetworkViewStep::setConfigurationMap( const QVariantMap& configurationMap )
{
    m_config->setRefreshIntervalMs(
        static_cast< int >( Calamares::getInteger( configurationMap, "refreshIntervalMs", 5000 ) ) );
    m_config->setConnectTimeoutMs(
        static_cast< int >( Calamares::getInteger( configurationMap, "connectTimeoutMs", 15000 ) ) );

    // Base reads qmlSearch / qmlFilename and resolves the QML to load.
    Calamares::QmlViewStep::setConfigurationMap( configurationMap );
}

QObject*
SxnNetworkViewStep::getConfig()
{
    return m_config;
}

void
SxnNetworkViewStep::onActivate()
{
    Calamares::QmlViewStep::onActivate();  // builds the QML, exposes `config`
    m_config->startAutoRefresh();
}

void
SxnNetworkViewStep::onLeave()
{
    m_config->stopAutoRefresh();
    Calamares::QmlViewStep::onLeave();
}
