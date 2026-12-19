// Test fixture for tools/i18n/CheckMessages.java (Apache License 2.0).
package org.demo.rb;

public class User
{
    String text()
    {
        // Messages.getString( "Gone.Key" ) is in a line comment.
        /* Messages.getString( "Gone.Other" ) is in a block comment. */
        return Messages.getString( "Rb.Greeting" ) + Messages.getString("Rb.Quoted");
    }
}
