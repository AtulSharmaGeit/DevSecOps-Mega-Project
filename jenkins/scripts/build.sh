#!/bin/bash
set -e
echo "🔨 Building .NET app..."
dotnet build
dotnet test
