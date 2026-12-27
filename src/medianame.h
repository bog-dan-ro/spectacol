/* Copyright (c) 2015-2026, BogDan Vatra <bogdan@kde.org>
   SPDX-License-Identifier: GPL-3.0-or-later */

#pragma once

#include <QRegularExpression>
#include <QString>

inline QString stripSaveTimestamps(QString name)
{
    using namespace Qt::StringLiterals;
    // Snapshots and recordings use '.', while tape exports use '_'.
    static const QRegularExpression timestamps(
            uR"((?:[._]\d{4}-\d{2}-\d{2}_\d{2}_\d{2}_\d{2}_\d{3})+\z)"_s);
    name.remove(timestamps);
    return name;
}
