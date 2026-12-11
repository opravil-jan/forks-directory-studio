// Test fixture for tools/i18n/CheckMessages.java (Apache License 2.0).
package org.bad;

public class User
{
    String text()
    {
        return Messages.getString( "Delete.Confirm" ) + Messages.getString( "Missing.Key" );
    }
}
